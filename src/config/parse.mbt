///|
pub fn RemoteTransport::to_wire(self : RemoteTransport) -> String {
  match self {
    Http => "http"
    StreamableHttp => "streamable-http"
    Sse => "sse"
  }
}

///|
pub impl FromJson for MCPServerEntry with fn from_json(
  json : Json,
  path : @json.JsonPath,
) -> MCPServerEntry raise @json.JsonDecodeError {
  let obj = expect_obj(json, path, "MCPServerEntry")
  let kind : MCPServerKind = match obj.get("command") {
    Some(String(command)) => {
      let args = opt_str_array(obj, "args").unwrap_or([])
      let env = opt_obj(obj, "env").unwrap_or({})
      Stdio(
        command~,
        args~,
        env~,
        cwd=opt_str(obj, "cwd"),
        keep_alive=opt_bool(obj, "keepAlive"),
      )
    }
    _ => {
      let url = req_str(obj, path, "MCPServerEntry", "url")
      let transport = match opt_str(obj, "transport") {
        Some("http") => Some(Http)
        Some("streamable-http") => Some(StreamableHttp)
        Some("sse") => Some(Sse)
        _ =>
          match infer_transport_type_from_url(url) {
            Ok("sse") => Some(Sse)
            Ok("http") => Some(Http)
            Ok(other) =>
              raise cfg_err(path, "MCPServerEntry: bad transport \{other}")
            Err(message) => raise cfg_err(path, message)
          }
      }
      let headers : Map[String, String] = Map([])
      if opt_obj(obj, "headers") is Some(headers_obj) {
        for key, value in headers_obj {
          if value is String(v) {
            headers[key] = v
          }
        }
      }
      Remote(
        url~,
        transport~,
        headers~,
        auth=opt_str(obj, "auth"),
        sse_read_timeout_ms=opt_int(obj, "sseReadTimeout"),
      )
    }
  }
  let tools : Map[String, Json] = Map([])
  if opt_obj(obj, "tools") is Some(tools_obj) {
    for key, value in tools_obj {
      tools[key] = value
    }
  }
  let include_tags : Array[String]? = opt_str_array(obj, "includeTags")
  let exclude_tags : Array[String]? = opt_str_array(obj, "excludeTags")
  let transform : ServerTransform? = if !tools.is_empty() ||
    include_tags is Some(_) ||
    exclude_tags is Some(_) {
    Some({
      tools,
      include_tags: include_tags.map(fn(tags) { @set.Set::from_array(tags) }),
      exclude_tags: exclude_tags.map(fn(tags) { @set.Set::from_array(tags) }),
    })
  } else {
    None
  }
  {
    kind,
    timeout: opt_int(obj, "timeout"),
    description: opt_str(obj, "description"),
    icon: opt_str(obj, "icon"),
    authentication: opt_obj(obj, "authentication"),
    transform,
  }
}

///|
/// A configuration object for MCP servers.
#derive(Debug, Eq)
pub(all) struct MCPConfig {
  mcp_servers : Map[String, MCPServerEntry]
}

///|
pub fn MCPConfig::new() -> MCPConfig {
  { mcp_servers: {}, }
}

///|
/// Add or update a server in the configuration.
pub fn MCPConfig::add_server(
  self : MCPConfig,
  name : String,
  server : MCPServerEntry,
) -> Unit {
  self.mcp_servers[name] = server
}

///|
pub impl FromJson for MCPConfig with fn from_json(
  json : Json,
  path : @json.JsonPath,
) -> MCPConfig raise @json.JsonDecodeError {
  let root = expect_obj(json, path, "MCPConfig")
  let servers : Map[String, Json] = match root.get("mcpServers") {
    Some(Object(servers)) => servers
    _ => {
      // Server configs at root wrap under mcpServers.
      let has_servers = {
        let mut found = false
        for _, value in root {
          if value is Object(entry) &&
            (entry.get("command") is Some(_) || entry.get("url") is Some(_)) {
            found = true
            break
          }
        }
        found
      }
      if has_servers {
        root
      } else {
        raise cfg_err(path, "MCPConfig: no mcpServers key")
      }
    }
  }
  let config = MCPConfig::new()
  for name, value in servers {
    config.mcp_servers[name] = @json.from_json(value)
  }
  config
}

///|
/// Parse MCP configuration from a JSON document.
pub fn config_from_json(json : Json) -> MCPConfig raise @json.JsonDecodeError {
  @json.from_json(json)
}

///|
/// Convert the configuration to a JSON document, omitting empty fields.
pub fn MCPConfig::to_json(self : MCPConfig) -> Json {
  let servers : Map[String, Json] = Map([])
  for name, entry in self.mcp_servers {
    servers[name] = MCPServerEntry::to_json(entry)
  }
  Json::object({ "mcpServers": Json(servers) })
}

///|
pub extend MCPConfig with @json.FromJson::{from_json}

///|
pub extend MCPConfig with Debug::{to_repr}

///|
pub extend MCPConfig with Eq::{not_equal, equal}

///|
pub extend MCPServerEntry with @json.FromJson::{from_json}

///|
pub extend MCPServerEntry with Debug::{to_repr}

///|
pub extend MCPServerEntry with Eq::{not_equal, equal}

///|
pub extend MCPServerEntry with ToJson::{to_json}

///|
pub extend MCPServerKind with Debug::{to_repr}

///|
pub extend MCPServerKind with Eq::{not_equal, equal}

///|
pub extend RemoteTransport with Debug::{to_repr}

///|
pub extend RemoteTransport with Eq::{not_equal, equal}

///|
pub extend ServerTransform with Debug::{to_repr}

///|
pub extend ServerTransform with Eq::{not_equal, equal}
