///|
/// Canonical MCP configuration format, mirroring fastmcp/mcp_config.py.
fn cfg_err(path : @json.JsonPath, message : String) -> @json.JsonDecodeError {
  @json.JsonDecodeError((path, message))
}

///|
fn expect_obj(
  json : Json,
  path : @json.JsonPath,
  context : String,
) -> Map[String, Json] raise @json.JsonDecodeError {
  guard json is Object(obj) else {
    raise cfg_err(path, "\{context}: expected object")
  }
  obj
}

///|
fn opt_str(obj : Map[String, Json], key : String) -> String? {
  match obj.get(key) {
    Some(String(v)) => Some(v)
    _ => None
  }
}

///|
fn req_str(
  obj : Map[String, Json],
  path : @json.JsonPath,
  context : String,
  key : String,
) -> String raise @json.JsonDecodeError {
  guard obj.get(key) is Some(String(v)) else {
    raise cfg_err(path, "\{context}: missing string field \{key}")
  }
  v
}

///|
fn opt_int(obj : Map[String, Json], key : String) -> Int32? {
  match obj.get(key) {
    Some(Number(v, ..)) => Some(v.to_int())
    _ => None
  }
}

///|
fn opt_bool(obj : Map[String, Json], key : String) -> Bool? {
  match obj.get(key) {
    Some(True) => Some(true)
    Some(False) => Some(false)
    _ => None
  }
}

///|
fn opt_str_array(obj : Map[String, Json], key : String) -> Array[String]? {
  match obj.get(key) {
    Some(Array(values)) =>
      Some(
        values.filter_map(fn(v) { if v is String(s) { Some(s) } else { None } }),
      )
    _ => None
  }
}

///|
fn opt_obj(obj : Map[String, Json], key : String) -> Map[String, Json]? {
  match obj.get(key) {
    Some(Object(v)) => Some(v)
    _ => None
  }
}

///|
fn put_str(obj : Map[String, Json], key : String, value : String) -> Unit {
  obj[key] = Json::string(value)
}

///|
fn put_opt_str(obj : Map[String, Json], key : String, value : String?) -> Unit {
  if value is Some(v) {
    obj[key] = Json::string(v)
  }
}

///|
fn put_opt_int(obj : Map[String, Json], key : String, value : Int32?) -> Unit {
  if value is Some(v) {
    obj[key] = Json::number(v.to_double())
  }
}

///|
fn put_opt_bool(obj : Map[String, Json], key : String, value : Bool?) -> Unit {
  if value is Some(v) {
    obj[key] = Json::boolean(v)
  }
}

///|
/// Infer `"sse"` or `"http"` from a remote server URL.
pub fn infer_transport_type_from_url(url : String) -> Result[String, String] {
  if !url.has_prefix("http") {
    return Err("Invalid URL: \{url}")
  }
  // Match /sse followed by /, ?, &, or end of string.
  let path_start = match url.find("://") {
    Some(authority_start) => {
      let rest = url[authority_start + 3:]
      match rest.find("/") {
        Some(index) => authority_start + 3 + index
        None => url.length()
      }
    }
    None => 0
  }
  let path = url[path_start:].to_owned()
  match path.find("/sse") {
    Some(index) => {
      let after = path.get_char(index + 4)
      if after is None ||
        after.unwrap() == '/' ||
        after.unwrap() == '?' ||
        after.unwrap() == '&' {
        Ok("sse")
      } else {
        Ok("http")
      }
    }
    None => Ok("http")
  }
}

///|
/// FastMCP-specific tool transforms and tag filters for a proxied server.
#derive(Debug, Eq)
pub(all) struct ServerTransform {
  /// Tool transform configs keyed by tool name.
  tools : Map[String, Json]
  include_tags : @set.Set[String]?
  exclude_tags : @set.Set[String]?
}

///|
/// The HTTP transports a client configuration may name.
#derive(Debug, Eq)
pub(all) enum RemoteTransport {
  Http
  StreamableHttp
  Sse
}

///|
/// One server entry: either a stdio command or a remote URL.
#derive(Debug, Eq)
pub(all) enum MCPServerKind {
  Stdio(
    command~ : String,
    args~ : Array[String],
    env~ : Map[String, Json],
    cwd~ : String?,
    keep_alive~ : Bool?,
  )
  Remote(
    url~ : String,
    transport~ : RemoteTransport?,
    headers~ : Map[String, String],
    /// Bearer token, or the literal "oauth".
    auth~ : String?,
    sse_read_timeout_ms~ : Int32?,
  )
}

///|
/// One server in a client configuration: how to reach it, and what to hand it when it starts.
#derive(Debug, Eq)
pub(all) struct MCPServerEntry {
  kind : MCPServerKind
  /// Per-request timeout in milliseconds; zero disables it.
  timeout : Int32?
  description : String?
  icon : String?
  authentication : Map[String, Json]?
  transform : ServerTransform?
}

///|
pub impl ToJson for MCPServerEntry with fn to_json(self : MCPServerEntry) -> Json {
  let obj : Map[String, Json] = Map([])
  match self.kind {
    Stdio(command~, args~, env~, cwd~, keep_alive~) => {
      put_str(obj, "command", command)
      obj["args"] = Json::array(args.map(Json::string))
      let env_obj : Map[String, Json] = Map([])
      for key, value in env {
        env_obj[key] = value
      }
      obj["env"] = Json(env_obj)
      put_opt_str(obj, "cwd", cwd)
      put_opt_bool(obj, "keepAlive", keep_alive)
    }
    Remote(url~, transport~, headers~, auth~, sse_read_timeout_ms~) => {
      put_str(obj, "url", url)
      put_opt_str(obj, "transport", transport.map(RemoteTransport::to_wire))
      let headers_obj : Map[String, Json] = Map([])
      for key, value in headers {
        headers_obj[key] = Json::string(value)
      }
      obj["headers"] = Json(headers_obj)
      put_opt_str(obj, "auth", auth)
      put_opt_int(obj, "sseReadTimeout", sse_read_timeout_ms)
    }
  }
  put_opt_int(obj, "timeout", self.timeout)
  put_opt_str(obj, "description", self.description)
  put_opt_str(obj, "icon", self.icon)
  if self.authentication is Some(auth) {
    obj["authentication"] = Json(auth)
  }
  if self.transform is Some(transform) {
    let tools_obj : Map[String, Json] = Map([])
    for key, value in transform.tools {
      tools_obj[key] = value
    }
    obj["tools"] = Json(tools_obj)
    if transform.include_tags is Some(tags) {
      obj["includeTags"] = Json::array(tags.to_array().map(Json::string))
    }
    if transform.exclude_tags is Some(tags) {
      obj["excludeTags"] = Json::array(tags.to_array().map(Json::string))
    }
  }
  Json(obj)
}
