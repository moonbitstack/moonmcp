// One JSON-RPC message in, at most one out. Which era a request belongs to is
// read off the request itself: the protocol version in `_meta` makes it a
// 2026-07-28 request, served on its own; `initialize` and everything without
// that `_meta` are served under the handshake revisions.

///|
let modern_versions : Array[String] = ["2026-07-28"]

///|
let legacy_versions : Array[String] = [
  "2025-11-25", "2025-06-18", "2025-03-26", "2024-11-05",
]

///|
let version_key = "io.modelcontextprotocol/protocolVersion"

///|
let server_info_key = "io.modelcontextprotocol/serverInfo"

///|
let client_info_key = "io.modelcontextprotocol/clientInfo"

///|
let client_capabilities_key = "io.modelcontextprotocol/clientCapabilities"

///|
let parse_error = -32700

///|
let invalid_request = -32600

///|
let method_not_found = -32601

///|
let invalid_params = -32602

///|
let internal_error = -32603

///|
let header_mismatch = -32020

///|
let unsupported_version = -32022

///|
/// The 2025-11-25 code for a resource that is not there; 2026-07-28 moved it to
/// `invalid_params`.
let legacy_not_found = -32002

///|
/// A JSON-RPC error on its way to becoming a response.
priv suberror Fail {
  Fail(code~ : Int32, message~ : String, data~ : Json?)
}

///|
fn fail(code : Int32, message : String, data? : Json) -> Fail {
  Fail(code~, message~, data~)
}

///|
/// The era a request was sent in.
priv enum Era {
  Modern(String)
  Legacy
}

///|
/// Answer one JSON-RPC message, the way every transport does (← the
/// low-level server's message loop). `None` is the answer to a notification.
/// A message that is not JSON-RPC at all is answered with the error JSON-RPC
/// prescribes, under a `null` id.
///
/// This is the form for a caller with no channel of its own, so a handler's
/// progress reports and log messages are dropped. A transport that can carry
/// them calls `handle_with`.
pub async fn Server::handle(self : Server, message : Json) -> Json? {
  match self.answer(message, channel=Channel::quiet()) {
    Some((_, reply)) => Some(reply)
    None => None
  }
}

///|
/// Answer one message over `channel`, which carries the request's headers and
/// whatever the handlers send beside the reply.
pub async fn Server::handle_with(
  self : Server,
  message : Json,
  channel~ : Channel,
) -> Json? {
  match self.answer(message, channel~) {
    Some((_, reply)) => Some(reply)
    None => None
  }
}

///|
/// The reply to `message` and the error code inside it, if it is an error;
/// a transport maps the code to its own status.
fn refusal(id : Json, f : Fail) -> (Int32?, Json) {
  let Fail(code~, message~, data~) = f
  let error : Map[String, Json] = {
    "code": Json(code),
    "message": Json(message),
  }
  if data is Some(d) {
    error["data"] = d
  }
  (Some(code), { "jsonrpc": "2.0", "id": id, "error": Json(error) })
}

///|
fn era_of(params : Map[String, Json]) -> Era {
  match params.get("_meta") {
    Some(Object(meta)) =>
      match meta.get(version_key) {
        Some(String(v)) => Modern(v)
        _ => Legacy
      }
    _ => Legacy
  }
}

///|
/// Whether a result is an ask for input rather than a finished answer: such a
/// result carries the input requests or the state to hand back on the retry.
fn is_input_ask(result : Json) -> Bool {
  guard result is Object(obj) else { return false }
  obj.contains("inputRequests") || obj.contains("requestState")
}

///|
/// The fields every 2026-07-28 result carries: `resultType`, the server's
/// identity in `_meta`, and on the cacheable ones the caching hints.
///
/// A result that asks for input says so in `resultType`, which is how a client
/// knows to answer the input requests and send the call again rather than
/// treat the reply as an answer.
fn Server::stamp(self : Server, result : Json, op : String) -> Json {
  guard result is Object(r) else { return result }
  let out = r.copy()
  out["resultType"] = if is_input_ask(result) {
    "input_required"
  } else {
    "complete"
  }
  let meta = match r.get("_meta") {
    Some(Object(m)) => m.copy()
    _ => Map([])
  }
  meta[server_info_key] = self.info.to_json()
  out["_meta"] = Json(meta)
  if op
    is ("server/discover"
    | "tools/list"
    | "resources/list"
    | "resources/templates/list"
    | "resources/read"
    | "prompts/list") {
    out["ttlMs"] = Json::number(self.ttl_ms.to_double())
    out["cacheScope"] = Json::string(self.scope.to_cache_scope().to_wire())
  }
  Json(out)
}

///|
/// Which specification revision a request was served under, for the parts of
/// the answer that differ between them.
fn Server::discover(self : Server) -> Json {
  let out : Map[String, Json] = {
    "supportedVersions": Json(
      [..modern_versions, ..legacy_versions].map(Json::string),
    ),
    "capabilities": self.capabilities(),
  }
  if self.instructions is Some(text) {
    out["instructions"] = Json(text)
  }
  Json(out)
}

///|
/// The handshake of the revisions before 2026-07-28: the client's version when
/// the server speaks it, else the newest one the server does.
fn Server::initialize(self : Server, params : Map[String, Json]) -> Json raise {
  guard params.get("protocolVersion") is Some(String(asked)) else {
    raise fail(invalid_params, "initialize needs a protocolVersion")
  }
  let version = if legacy_versions.contains(asked) {
    asked
  } else {
    legacy_versions[0]
  }
  let out : Map[String, Json] = {
    "protocolVersion": Json(version),
    "capabilities": self.capabilities(),
    "serverInfo": self.info.to_json(),
  }
  if self.instructions is Some(text) {
    out["instructions"] = Json(text)
  }
  Json(out)
}

///|
fn Server::capabilities(self : Server) -> Json {
  let out : Map[String, Json] = {
    "tools": { "listChanged": true },
    "resources": { "subscribe": true, "listChanged": true },
    "prompts": { "listChanged": true },
    "logging": Json::object(Map([])),
  }
  if self.completer is Some(_) {
    out["completions"] = Json::object(Map([]))
  }
  Json(out)
}

///|
/// A call checked against the tool's input schema, then run. A wrong argument
/// or a failing tool is a result marked `isError`, which the model reads and
/// can correct itself from; only a tool that is not there is a protocol error.
///
/// A tool that asks for input instead of answering ends the leg with the ask,
/// which the client answers by sending the same call with the answers and the
/// state it was given.
