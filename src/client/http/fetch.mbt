// Adapter routing MCP Streamable HTTP + SSE exchanges through `@moonfetch.HttpTransport`.

///|
/// Connect to `url` using an arbitrary `@moonfetch.HttpTransport` (`@moonfetch.Client`,
/// `@moonfetch.CachedTransport`, `@moonfetch.MockTransport`, or a custom implementation).
pub fn Http::with_transport(
  url : String,
  transport : &@moonfetch.HttpTransport,
  version~ : String = "2026-07-28",
  token? : () -> String?,
  renew? : async (Int32, String) -> Bool,
) -> Http {
  {
    url,
    version,
    token: token.unwrap_or(fn() -> String? { None }),
    renew,
    session: Ref(None),
    beside: Ref(None),
    last_event: Ref(None),
    retry_ms: Ref(1000),
    answer: Ref(None),
    transport: Some(transport),
  }
}

///|
fn headers_pairs(headers : @net.Headers) -> Array[(String, String)] {
  let out : Array[(String, String)] = []
  for pair in headers {
    out.push((pair.0.to_string(), pair.1))
  }
  out
}

///|
fn parse_sse_frames(body : Bytes) -> Array[Frame] {
  let text = @utf8.decode_lossy(body[:])
  let parser = @sse.Parser::new()
  let saw_meta = Ref(false)
  let frames : Array[Frame] = []
  let mut saw_trailing_blank = false
  for line in text.split("\n"[:]) {
    let raw = line.to_owned()
    saw_trailing_blank = raw.trim(chars="\r").is_empty()
    match step_sse_line(parser, raw, saw_meta) {
      Some(frame) => frames.push(frame)
      None => ()
    }
  }
  if !saw_trailing_blank {
    match step_sse_line(parser, "", saw_meta) {
      Some(frame) => frames.push(frame)
      None => ()
    }
  }
  frames
}

///|
async fn Http::exchange_via_transport(
  self : Http,
  transport : &@moonfetch.HttpTransport,
  message : Json,
  on_notification : async (Json) -> Unit,
) -> Sent {
  let req = @moonfetch.Request::new(
    @method.Method::Post,
    self.url,
    headers=headers_pairs(self.headers_for(message)),
    body=@moonfetch.Body::Bytes(@utf8.encode(@moonjson.dumps(message))),
  )
  let response = transport.round_trip(req) catch {
    e => return bad_reply(-32603, "\{e}")
  }
  match response.header("mcp-session-id") {
    Some(session) => self.session.val = Some(session)
    None => ()
  }
  let challenge = response.header("www-authenticate")
  let status = response.status
  if status >= 400 {
    let parsed : Json? = Some(response.json()) catch { _ => None }
    let reply = match parsed {
      Some(reply) if is_reply(reply) => reply
      _ =>
        {
          "jsonrpc": "2.0",
          "id": Json::null(),
          "error": {
            "code": Json::number(-32603.0),
            "message": Json::string("HTTP \{status}: \{response.reason}"),
          },
        }
    }
    return { status, challenge, reply, }
  }
  let streamed = match response.header("content-type") {
    Some(kind) => kind.contains("text/event-stream")
    None => false
  }
  if !streamed {
    let parsed : Json? = Some(response.json()) catch { _ => None }
    let reply = match parsed {
      Some(reply) => reply
      None => bad_reply(-32700, "The reply is not JSON").reply
    }
    return { status, challenge, reply, }
  }
  for frame in parse_sse_frames(response.body) {
    self.remember_frame(frame)
    guard frame.data is Some(text) else { continue }
    let parsed : Json? = Some(@moonjson.loads(text, @moonjson.strict)) catch {
      _ => None
    }
    guard parsed is Some(msg) else { continue }
    if is_reply(msg) {
      return { status, challenge, reply: msg, }
    }
    self.dispatch(msg, on_notification)
  }
  self.reopen_via_transport(transport, on_notification)
}

///|
async fn Http::reopen_via_transport(
  self : Http,
  transport : &@moonfetch.HttpTransport,
  on_notification : async (Json) -> Unit,
) -> Sent {
  if self.retry_ms.val > 0 {
    @async.sleep(self.retry_ms.val)
  }
  let headers : Array[(String, String)] = [
    ("accept", "text/event-stream"),
    ("mcp-protocol-version", self.version),
  ]
  match (self.token)() {
    Some(token) => headers.push(("authorization", "Bearer " + token))
    None => ()
  }
  match self.last_event.val {
    Some(id) => headers.push(("last-event-id", id))
    None => ()
  }
  match self.session.val {
    Some(session) => headers.push(("mcp-session-id", session))
    None => ()
  }
  let req = @moonfetch.Request::new(@method.Method::Get, self.url, headers~)
  let response = transport.round_trip(req) catch {
    e => return bad_reply(-32603, "\{e}")
  }
  match response.header("mcp-session-id") {
    Some(session) => self.session.val = Some(session)
    None => ()
  }
  for frame in parse_sse_frames(response.body) {
    self.remember_frame(frame)
    guard frame.data is Some(text) else { continue }
    let parsed : Json? = Some(@moonjson.loads(text, @moonjson.strict)) catch {
      _ => None
    }
    guard parsed is Some(msg) else { continue }
    if is_reply(msg) {
      return { status: 200, challenge: None, reply: msg, }
    }
    self.dispatch(msg, on_notification)
  }
  bad_reply(-32603, "The stream ended without a reply")
}

///|
async fn Http::tell_via_transport(
  self : Http,
  transport : &@moonfetch.HttpTransport,
  message : Json,
) -> Unit {
  let req = @moonfetch.Request::new(
    @method.Method::Post,
    self.url,
    headers=headers_pairs(self.headers_for(message)),
    body=@moonfetch.Body::Bytes(@utf8.encode(@moonjson.dumps(message))),
  )
  let response = transport.round_trip(req) catch { _ => return }
  match response.header("mcp-session-id") {
    Some(session) => self.session.val = Some(session)
    None => ()
  }
}

///|
async fn Http::listen_via_transport(
  self : Http,
  transport : &@moonfetch.HttpTransport,
  message : Json,
  on_notification : async (Json) -> Unit,
) -> Unit {
  let headers = headers_pairs(self.headers_for(message))
  headers.push(("accept", "text/event-stream"))
  let req = @moonfetch.Request::new(
    @method.Method::Post,
    self.url,
    headers~,
    body=@moonfetch.Body::Bytes(@utf8.encode(@moonjson.dumps(message))),
  )
  let response = transport.round_trip(req) catch { _ => return }
  match response.header("mcp-session-id") {
    Some(session) => self.session.val = Some(session)
    None => ()
  }
  if response.status >= 400 {
    return
  }
  for frame in parse_sse_frames(response.body) {
    guard frame.data is Some(text) else { continue }
    let parsed : Json? = Some(@moonjson.loads(text, @moonjson.strict)) catch {
      _ => None
    }
    guard parsed is Some(msg) else { continue }
    if is_reply(msg) {
      return
    }
    self.dispatch(msg, on_notification)
  }
}

///|
async fn Http::reply_via_transport(
  self : Http,
  transport : &@moonfetch.HttpTransport,
  reply : Json,
) -> Unit {
  let headers : Array[(String, String)] = [
    ("content-type", "application/json"),
    ("accept", "application/json, text/event-stream"),
    ("mcp-protocol-version", self.version),
  ]
  match self.session.val {
    Some(session) => headers.push(("mcp-session-id", session))
    None => ()
  }
  let req = @moonfetch.Request::new(
    @method.Method::Post,
    self.url,
    headers~,
    body=@moonfetch.Body::Bytes(@utf8.encode(@moonjson.dumps(reply))),
  )
  ignore(transport.round_trip(req) catch { _ => return })
}
