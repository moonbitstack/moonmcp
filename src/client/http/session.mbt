///|
async fn Http::reply_with(self : Http, reply : Json) -> Unit {
  if self.transport is Some(tr) {
    self.reply_via_transport(tr, reply)
    return
  }
  let client = @net.Client::Client(origin_of(self.url)) catch { _ => return }
  defer client.close()
  let headers : @net.Headers = {
    "content-type": "application/json",
    "accept": "application/json, text/event-stream",
    "mcp-protocol-version": self.version,
  }
  match self.session.val {
    Some(session) => headers["mcp-session-id"] = session
    None => ()
  }
  let response = client.post(
    path_of(self.url),
    @utf8.encode(@moonjson.dumps(reply)),
    extra_headers=headers,
  ) catch {
    _ => return
  }
  ignore(response)
}

///|
/// The headers every message of this connection carries.
fn Http::headers_for(self : Http, message : Json) -> @net.Headers {
  let operation = @server.method_of(message).unwrap_or("")
  let headers : @net.Headers = {
    "content-type": "application/json",
    "accept": "application/json, text/event-stream",
    "mcp-protocol-version": self.version,
    "mcp-method": operation,
  }
  match @server.params_of(message).get("name") {
    Some(String(name)) if operation == "tools/call" ||
      operation == "prompts/get" => headers["mcp-name"] = name
    _ => ()
  }
  match @server.params_of(message).get("uri") {
    Some(String(uri)) if operation == "resources/read" =>
      headers["mcp-name"] = uri
    _ => ()
  }
  match (self.token)() {
    Some(token) => headers["authorization"] = "Bearer " + token
    None => ()
  }
  match self.session.val {
    Some(session) => headers["mcp-session-id"] = session
    None => ()
  }
  headers
}

///|
/// Keep the session the server named, so that later messages join it.
fn Http::remember_session(self : Http, headers : @net.Headers) -> Unit {
  match header_of(headers, "mcp-session-id") {
    Some(session) => self.session.val = Some(session)
    None => ()
  }
}

///|
/// One field of a header map, whatever its case.
fn header_of(headers : @net.Headers, name : String) -> String? {
  for pair in headers {
    if pair.0.to_string().to_lower() == name.to_lower() {
      return Some(pair.1)
    }
  }
  None
}

///|
/// The scheme and authority of `url`, without its path: what a connection is
/// opened to.
fn origin_of(url : String) -> String {
  match url.find("://") {
    Some(k) =>
      match url.exact_view(start=k + 3).to_owned().find("/") {
        Some(slash) => url.exact_view(end=k + 3 + slash).to_owned()
        None => url
      }
    None => url
  }
}

///|
/// The path part of a URL, which is what the request line carries.
fn path_of(url : String) -> String {
  match url.find("://") {
    Some(k) =>
      match url.exact_view(start=k + 3).to_owned().find("/") {
        Some(slash) => url.exact_view(start=k + 3 + slash).to_owned()
        None => "/"
      }
    None => url
  }
}

///|
/// The whole body of a reply, however it is chunked.
async fn read_body(client : @net.Client) -> Bytes {
  let out = Buffer()
  while true {
    let chunk = client.read_some() catch { _ => None }
    guard chunk is Some(chunk) else { break }
    out.write_bytesview(chunk)
  }
  out.to_bytes()
}

///|
/// Whether a stream message answers the request rather than reporting on it.
fn is_reply(message : Json) -> Bool {
  match message {
    Object(obj) => obj.contains("result") || obj.contains("error")
    _ => false
  }
}

///|
/// One event of an SSE stream: the `data:` lines joined, and the `id` and
/// `retry` fields that came with it.
priv struct Frame {
  data : String?
  id : String?
  retry : Int32?
}

///|
/// The next event on an SSE stream. `None` at the end of the stream.
///
/// An event that carries only `id` and `retry` — the priming event a stream
/// opens with — comes back with `data` unset and is still an event: it is what
/// a reconnection has to remember.
fn step_sse_line(
  parser : @sse.Parser,
  line : String,
  saw_meta : Ref[Bool],
) -> Frame? {
  let trimmed = line.trim(chars="\r\n").to_owned()
  let events = parser.push((trimmed + "\n")[:])
  if events.length() > 0 {
    let ev = events[0]
    return Some({ data: Some(ev.data), id: ev.id, retry: ev.retry, })
  }
  if trimmed.is_empty() {
    if saw_meta.val {
      saw_meta.val = false
      return Some({ data: None, id: parser.last_id(), retry: parser.retry(), })
    }
    return None
  }
  if trimmed.has_prefix("id:") || trimmed.has_prefix("retry:") {
    saw_meta.val = true
  }
  None
}

///|
async fn read_frame(client : @net.Client) -> Frame? {
  let parser = @sse.Parser::new()
  let saw_meta = Ref(false)
  while true {
    let line = client.read_until("\n") catch { _ => return None }
    guard line is Some(line) else { return None }
    match step_sse_line(parser, line, saw_meta) {
      Some(frame) => return Some(frame)
      None => ()
    }
  }
  None
}

///|
/// A reply for a failure this client made up, so that a caller sees the same
/// shape as a refusal from the server.
fn bad_reply(code : Int32, message : String) -> Sent {
  {
    status: 200,
    challenge: None,
    reply: {
      "jsonrpc": "2.0",
      "id": Json::null(),
      "error": {
        "code": Json::number(code.to_double()),
        "message": Json::string(message),
      },
    },
  }
}

///|
/// Return the current `Mcp-Session-Id` negotiated with the server, if any.
pub fn Http::session_id(self : Http) -> String? {
  self.session.val
}

///|
/// Whether an HTTP status indicates an expired or evicted stateful session
/// that should trigger a transparent re-handshake.
pub fn needs_rehandshake(status : Int32, had_session : Bool) -> Bool {
  had_session && status == 404
}

///|
/// Forget the stored session id so the next request negotiates a fresh one.
pub fn Http::clear_session(self : Http) -> Unit {
  self.session.val = None
}

///|
pub extend Http with @client.Transport::{ask, tell, listen, close, answer_with}
