///|
/// Match a URI against a template and extract both path and query
/// parameters, percent-decoded.
///
/// `list_params` names non-exploded query parameters that hold lists; their
/// first value is comma-split per RFC 6570 section 3.2.8. Pass pre-parsed
/// `segments` when the caller already holds them.
pub fn match_uri_template(
  uri : String,
  uri_template : String,
  list_params~ : Array[String] = [],
  segments? : Array[TemplateSegment],
) -> Map[String, Json]? {
  // A fragment is not part of the resource identity; drop it before
  // splitting off the query unless the template spells out a literal `#`.
  let uri = if uri_template.contains("#") {
    uri
  } else {
    match uri.find("#") {
      Some(index) => uri[:index].to_owned()
      None => uri
    }
  }
  let mut path_part = uri
  let mut query_part = ""
  match uri.find("?") {
    Some(index) => {
      path_part = uri[:index].to_owned()
      query_part = uri[index + 1:].to_owned()
    }
    None => ()
  }
  let segs = match segments {
    Some(segs) => segs
    None => parse_template(uri_template)
  }
  let u = path_part.to_array()
  guard match_segments(segs, 0, u, 0, {}) is Some(raw_params) else {
    return None
  }
  // Percent-decode captured path values.
  let params : Map[String, Json] = Map([])
  for name, value in raw_params {
    params[name] = json_of_param(unquote(value))
  }
  if query_part.length() > 0 {
    // Repeated keys collect; blank values are preserved so callers can
    // distinguish "explicitly empty" from "missing".
    let parsed_query : Map[String, Array[String]] = Map([])
    let raw_query : Map[String, String] = Map([])
    for pair in query_part.split("&") {
      let pair_str = pair.to_owned()
      if pair_str.is_empty() {
        continue
      }
      let mut name = ""
      let mut value = ""
      match pair_str.find("=") {
        Some(index) => {
          name = unquote_plus(pair_str[:index].to_owned())
          value = pair_str[index + 1:].to_owned()
        }
        None => {
          name = unquote_plus(pair_str)
          value = ""
        }
      }
      let decoded = unquote_plus(value)
      match parsed_query.get(name) {
        Some(existing) => existing.push(decoded)
        None => parsed_query[name] = [decoded]
      }
      if raw_query.get(name) is None {
        raw_query[name] = value
      }
    }
    let exploded = extract_exploded_query_params(uri_template)
    let query_names = extract_query_params(uri_template)
    for name in query_names {
      guard parsed_query.get(name) is Some(values) else { continue }
      // Hyphens normalise to underscores; path params win.
      let key = name.replace(old="-", new="_")
      if params.get(key) is Some(_) {
        continue
      }
      let is_exploded = {
        let mut found = false
        for candidate in exploded {
          if candidate == name {
            found = true
            break
          }
        }
        found
      }
      let is_list = {
        let mut found = false
        for candidate in list_params {
          if candidate == name {
            found = true
            break
          }
        }
        found
      }
      if is_exploded {
        params[key] = Json::array(values.map(Json::string))
      } else if is_list {
        let raw = raw_query.get(name).unwrap_or("")
        if raw.is_empty() {
          params[key] = Json::array([])
        } else {
          let items : Array[Json] = []
          for item in raw.split(",") {
            items.push(Json::string(unquote_plus(item.to_owned())))
          }
          params[key] = Json::array(items)
        }
      } else {
        params[key] = Json::string(values[0])
      }
    }
  }
  Some(params)
}

///|
fn json_param_to_string(value : Json) -> String {
  match value {
    String(text) => text
    _ => @moonjson.dumps(value)
  }
}

///|
/// Expand a URI template with parameters — the inverse of
/// `match_uri_template`. Params use underscored keys but templates may use
/// hyphens, so both spellings are tried.
pub fn expand_uri_template(
  uri_template : String,
  params : Map[String, Json],
) -> String {
  let chars = uri_template.to_array()
  let buf = StringBuilder::StringBuilder()
  let lit = StringBuilder::StringBuilder()

  fn flush_literal(buf : StringBuilder, lit : StringBuilder) -> Unit {
    buf.write_string(encode_literal(lit.to_string()))
    lit.reset()
  }

  fn expand_query(inner : String) -> Unit {
    let parts : Array[String] = []
    for raw in inner.split(",") {
      let mut name = raw.to_owned().trim().to_owned()
      let exploded = name.has_suffix("*")
      if exploded {
        name = name[:name.length() - 1].to_owned()
      }
      let underscored = name.replace(old="-", new="_")
      let value = match params.get(name) {
        Some(value) => Some(value)
        None => params.get(underscored)
      }
      guard value is Some(value) else { continue }
      let encoded_name = pct_encode(name)
      match value {
        Array(values) =>
          if exploded {
            for v in values {
              parts.push(
                "\{encoded_name}=\{pct_encode(json_param_to_string(v))}",
              )
            }
          } else if values.length() > 0 {
            let joined = values
              .map(fn(v) { pct_encode(json_param_to_string(v)) })
              .join(",")
            parts.push("\{encoded_name}=\{joined}")
          }
        value => {
          let text = json_param_to_string(value)
          parts.push("\{encoded_name}=\{pct_encode(text)}")
        }
      }
    }
    if parts.length() > 0 {
      let query = parts.join("&")
      buf.write_string("?\{query}")
    }
  }

  let mut i = 0
  while i < chars.length() {
    if chars[i] == '{' {
      // Find the closing brace.
      let mut j = i + 1
      while j < chars.length() && chars[j] != '}' {
        j += 1
      }
      if j < chars.length() {
        let inner_buf = StringBuilder::StringBuilder()
        let mut k = i + 1
        while k < j {
          inner_buf.write_char(chars[k])
          k += 1
        }
        let inner = inner_buf.to_string()
        if inner.has_prefix("?") {
          flush_literal(buf, lit)
          expand_query(inner[1:].to_owned())
          i = j + 1
          continue
        }
        flush_literal(buf, lit)
        let mut name = inner
        let mut wildcard = false
        if name.has_suffix("*") {
          wildcard = true
          name = name[:name.length() - 1].to_owned()
        }
        let underscored = name.replace(old="-", new="_")
        let hyphenated = name.replace(old="_", new="-")
        let forms : Array[String] = [name]
        if underscored != name {
          forms.push(underscored)
        }
        if hyphenated != name {
          forms.push(hyphenated)
        }
        let mut substituted = false
        for form in forms {
          if substituted {
            break
          }
          match params.get(form) {
            Some(value) => {
              let text = json_param_to_string(value)
              buf.write_string(
                if wildcard {
                  pct_encode(text, safe="/")
                } else {
                  pct_encode(text)
                },
              )
              substituted = true
            }
            None => ()
          }
        }
        if !substituted {
          buf.write_char('{')
          buf.write_string(name)
          if wildcard {
            buf.write_char('*')
          }
          buf.write_char('}')
        }
        i = j + 1
        continue
      }
    }
    lit.write_char(chars[i])
    i += 1
  }
  flush_literal(buf, lit)
  buf.to_string()
}

///|
/// Build the URI a forwarding layer (mount or proxy) sends to the server
/// behind it: the path is expanded from the template, but the query string
/// is carried over from the incoming URI byte for byte.
pub fn forward_uri(
  uri_template : String,
  params : Map[String, Json],
  uri : String,
) -> String {
  let path_template = strip_query_blocks(uri_template)
  let forwarded = expand_uri_template(path_template, params)
  match uri.find("?") {
    Some(index) => {
      let query = uri[index + 1:].to_owned()
      let result = "\{forwarded}?\{query}"
      result
    }
    None => forwarded
  }
}

///|
/// Expand any RFC 6570 Level 1-4 URI template via `@moonurl/template`.
pub fn expand_rfc6570(
  uri_template : String,
  params : Map[String, Json],
) -> String raise @template.Refused {
  let tpl = @template.Template::decode(uri_template)
  let vars : Map[String, @template.Value] = Map([])
  for key, value in params {
    let encoded : @template.Value = match value {
      String(s) => Text(s)
      Array(items) => List(items.map(json_param_to_string))
      Object(obj) => {
        let pairs : Array[(String, String)] = []
        for k, v in obj {
          pairs.push((k, json_param_to_string(v)))
        }
        Pairs(pairs)
      }
      other => Text(json_param_to_string(other))
    }
    vars[key] = encoded
  }
  tpl.expand(vars)
}

///|
/// Capture variables from `uri` against an RFC 6570 template via
/// `@moonurl/template`.
pub fn match_rfc6570(
  uri : String,
  uri_template : String,
) -> Map[String, String]? {
  let tpl = @template.Template::decode(uri_template) catch { _ => return None }
  match tpl.capture(uri) {
    Some(pairs) => {
      let out : Map[String, String] = Map([])
      for pair in pairs {
        out[pair.0] = pair.1
      }
      Some(out)
    }
    None => None
  }
}
