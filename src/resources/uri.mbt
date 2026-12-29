/// RFC 6570 URI template machinery mirroring fastmcp/resources/template.py.
///
/// Supports the same subset as fastmcp: `{var}` simple path parameters,
/// `{var*}` wildcard path parameters and `{?a,b}` / `{?list*}` query blocks.

///|
/// RFC 3986 reserved characters, which stay as written in a template literal.
let reserved : String = ":/?#[]@!$&'()*+,;="

///|
fn is_unreserved_char(ch : Char) -> Bool {
  (ch >= 'A' && ch <= 'Z') ||
  (ch >= 'a' && ch <= 'z') ||
  (ch >= '0' && ch <= '9') ||
  ch == '-' ||
  ch == '.' ||
  ch == '_' ||
  ch == '~'
}

///|
fn hex_digit_value(ch : Char) -> Int32? {
  if ch >= '0' && ch <= '9' {
    Some(ch.to_int() - '0'.to_int())
  } else if ch >= 'a' && ch <= 'f' {
    Some(ch.to_int() - 'a'.to_int() + 10)
  } else if ch >= 'A' && ch <= 'F' {
    Some(ch.to_int() - 'A'.to_int() + 10)
  } else {
    None
  }
}

///|
fn is_hex_digit(ch : Char) -> Bool {
  hex_digit_value(ch) is Some(_)
}

///|
fn write_hex_byte(buf : StringBuilder, byte : Byte) -> Unit {
  let digits = "0123456789ABCDEF"
  buf.write_char('%')
  buf.write_char(digits.get_char((byte / 16).to_int()).unwrap())
  buf.write_char(digits.get_char((byte % 16).to_int()).unwrap())
}

///|
/// Percent-encode `text`, keeping unreserved characters plus `safe`.
pub fn pct_encode(text : String, safe~ : String = "") -> String {
  let buf = StringBuilder::StringBuilder()
  for ch in text {
    if is_unreserved_char(ch) ||
      (safe.length() > 0 && safe.contains(ch.to_string())) {
      buf.write_char(ch)
    } else {
      for byte in @utf8.encode(ch.to_string()) {
        write_hex_byte(buf, byte)
      }
    }
  }
  buf.to_string()
}

///|
/// Percent-encode literal template text per RFC 6570 section 3.1.
///
/// Existing `%XX` triplets pass through so an already-encoded literal is not
/// encoded twice; everything else keeps reserved and unreserved characters
/// and encodes the rest.
pub fn encode_literal(text : String) -> String {
  let chars = text.to_array()
  let buf = StringBuilder::StringBuilder()
  let mut i = 0
  while i < chars.length() {
    if chars[i] == '%' &&
      i + 2 < chars.length() &&
      is_hex_digit(chars[i + 1]) &&
      is_hex_digit(chars[i + 2]) {
      buf.write_char(chars[i])
      buf.write_char(chars[i + 1])
      buf.write_char(chars[i + 2])
      i += 3
    } else {
      let ch = chars[i]
      if is_unreserved_char(ch) || reserved.contains(ch.to_string()) {
        buf.write_char(ch)
      } else {
        for byte in @utf8.encode(ch.to_string()) {
          write_hex_byte(buf, byte)
        }
      }
      i += 1
    }
  }
  buf.to_string()
}

///|
fn unquote(value : String) -> String {
  @percent.decode_lossy(value)
}

///|
fn unquote_plus(value : String) -> String {
  @percent.decode_lossy(value.replace(old="+", new="%20"))
}

///|
/// One parsed chunk of a template's path portion.
pub(all) enum TemplateSegment {
  Literal(Array[Char])
  PathVar(name~ : String, wildcard~ : Bool)
}

///|
fn strip_query_blocks(uri_template : String) -> String {
  let buf = StringBuilder::StringBuilder()
  let chars = uri_template.to_array()
  let mut i = 0
  while i < chars.length() {
    if chars[i] == '{' && i + 1 < chars.length() && chars[i + 1] == '?' {
      let mut j = i + 2
      while j < chars.length() && chars[j] != '}' {
        j += 1
      }
      if j < chars.length() {
        i = j + 1
      } else {
        buf.write_char(chars[i])
        i += 1
      }
    } else {
      buf.write_char(chars[i])
      i += 1
    }
  }
  buf.to_string()
}

///|
/// Parse the path portion of a URI template into literal and variable
/// segments; query blocks are dropped for path matching.
pub fn parse_template(uri_template : String) -> Array[TemplateSegment] {
  let stripped = strip_query_blocks(uri_template)
  let segments : Array[TemplateSegment] = []
  let chars = stripped.to_array()
  let buf : Array[Char] = []
  fn flush(segments : Array[TemplateSegment], buf : Array[Char]) -> Unit {
    if buf.length() > 0 {
      segments.push(Literal(buf.copy()))
      buf.clear()
    }
  }
  let mut i = 0
  while i < chars.length() {
    if chars[i] == '{' {
      let mut j = i + 1
      while j < chars.length() && chars[j] != '}' {
        j += 1
      }
      if j < chars.length() {
        flush(segments, buf)
        let name_buf = StringBuilder::StringBuilder()
        let mut k = i + 1
        while k < j {
          name_buf.write_char(chars[k])
          k += 1
        }
        let mut name = name_buf.to_string()
        let mut wildcard = false
        if name.has_suffix("*") {
          wildcard = true
          name = name[:name.length() - 1].to_owned()
        }
        segments.push(PathVar(name~, wildcard~))
        i = j + 1
        continue
      }
    }
    buf.push(chars[i])
    i += 1
  }
  flush(segments, buf)
  segments
}

///|
/// Extract query parameter names from RFC 6570 `{?param1,param2}` syntax.
///
/// The explode modifier is stripped, so `{?tags*}` yields `tags`.
pub fn extract_query_params(uri_template : String) -> Array[String] {
  let names : Array[String] = []
  let block = query_block(uri_template)
  guard block is Some(inner) else { return names }
  for raw in inner.split(",") {
    let name = raw.to_owned().trim()
    if name.has_suffix("*") {
      names.push(name[:name.length() - 1].to_owned())
    } else {
      names.push(name.to_owned())
    }
  }
  names
}

///|
/// Extract query parameter names declared with the explode modifier:
/// `{?tags*}` marks `tags` as repeatable.
pub fn extract_exploded_query_params(uri_template : String) -> Array[String] {
  let names : Array[String] = []
  let block = query_block(uri_template)
  guard block is Some(inner) else { return names }
  for raw in inner.split(",") {
    let name = raw.to_owned().trim()
    if name.has_suffix("*") {
      names.push(name[:name.length() - 1].to_owned())
    }
  }
  names
}

///|
fn query_block(uri_template : String) -> String? {
  let chars = uri_template.to_array()
  let mut i = 0
  while i < chars.length() {
    if chars[i] == '{' && i + 1 < chars.length() && chars[i + 1] == '?' {
      let mut j = i + 2
      while j < chars.length() && chars[j] != '}' {
        j += 1
      }
      if j < chars.length() {
        let buf = StringBuilder::StringBuilder()
        let mut k = i + 2
        while k < j {
          buf.write_char(chars[k])
          k += 1
        }
        return Some(buf.to_string())
      }
      return None
    }
    i += 1
  }
  None
}

///|
fn chars_to_string(u : Array[Char], start : Int32, end_ : Int32) -> String {
  let buf = StringBuilder::StringBuilder()
  for i in start..<end_ {
    buf.write_char(u[i])
  }
  buf.to_string()
}

///|
/// Match consecutive `%XX` triplets at `pos` against the UTF-8 bytes of
/// `want`; hex digits may be either case. Returns the position after the
/// matched triplets.
fn match_percent_encoded(u : Array[Char], pos : Int32, want : Bytes) -> Int32? {
  let count = want.length()
  guard pos + 3 * count <= u.length() else { return None }
  for i in 0..<count {
    let at = pos + 3 * i
    guard u[at] == '%' && is_hex_digit(u[at + 1]) && is_hex_digit(u[at + 2]) else {
      return None
    }
    let hi = hex_digit_value(u[at + 1]).unwrap()
    let lo = hex_digit_value(u[at + 2]).unwrap()
    if hi * 16 + lo != want[i].to_int() {
      return None
    }
  }
  Some(pos + 3 * count)
}

///|
fn match_literal(
  segs : Array[TemplateSegment],
  seg_idx : Int32,
  lit : Array[Char],
  k : Int32,
  u : Array[Char],
  pos : Int32,
  params : Map[String, String],
) -> Map[String, String]? {
  if k == lit.length() {
    return match_segments(segs, seg_idx + 1, u, pos, params)
  }
  let want = @utf8.encode(lit[k].to_string())
  // Option 1: the character as written.
  if pos < u.length() && u[pos] == lit[k] {
    let matched = match_literal(segs, seg_idx, lit, k + 1, u, pos + 1, params)
    if matched is Some(_) {
      return matched
    }
  }
  // Option 2: the character percent-encoded, hex digits in either case.
  match match_percent_encoded(u, pos, want) {
    Some(next) => match_literal(segs, seg_idx, lit, k + 1, u, next, params)
    None => None
  }
}

///|
fn match_segments(
  segs : Array[TemplateSegment],
  seg_idx : Int32,
  u : Array[Char],
  pos : Int32,
  params : Map[String, String],
) -> Map[String, String]? {
  if seg_idx == segs.length() {
    return if pos == u.length() { Some(params) } else { None }
  }
  match segs[seg_idx] {
    Literal(lit) => match_literal(segs, seg_idx, lit, 0, u, pos, params)
    PathVar(name~, wildcard~) => {
      let mut result : Map[String, String]? = None
      if wildcard {
        // `.+` captures across segments; longest candidate first.
        let mut end_ = u.length()
        while end_ >= pos + 1 && result is None {
          let next_params = params.copy()
          next_params[name] = chars_to_string(u, pos, end_)
          let matched = match_segments(segs, seg_idx + 1, u, end_, next_params)
          if matched is Some(_) {
            result = matched
          }
          end_ -= 1
        }
      } else {
        // `[^/]+` captures within one segment.
        let mut end_ = pos + 1
        while end_ <= u.length() && result is None {
          if u[end_ - 1] == '/' {
            break
          }
          let next_params = params.copy()
          next_params[name] = chars_to_string(u, pos, end_)
          let matched = match_segments(segs, seg_idx + 1, u, end_, next_params)
          if matched is Some(_) {
            result = matched
          }
          end_ += 1
        }
      }
      result
    }
  }
}

///|
fn json_of_param(value : String) -> Json {
  Json::string(value)
}
