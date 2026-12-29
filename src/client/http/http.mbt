// The HTTP transport: one POST per message, an ordinary JSON body or an SSE
// stream in answer, as the 2026-07-28 transport allows.

///|
/// A client over Streamable HTTP (← the transport of the same name).
///
/// Every message is a POST to `url` with the request metadata headers the
/// revision asks for. The reply is read as `application/json`, or as
/// `text/event-stream` when the server chose to stream: the notifications on
/// that stream are handed to the caller and the message that ends it is the
/// reply.
///
/// A stream that closes before the reply arrives is asked for again with a
/// `GET` carrying `Last-Event-ID`, after waiting the number of milliseconds the
/// stream's `retry` field asked for (SEP-1699): that is how a server that keeps
/// a tool's answer for later hands it over.
///
/// `token` is read before each message and sent as the bearer when it gives
/// one; `renew` is called when the server answers `401` or `403`, with the
/// status and the `WWW-Authenticate` header, and the message is sent once more
/// when it says a new token was obtained.
pub struct Http {
  url : String
  version : String
  token : () -> String?
  renew : (async (Int32, String) -> Bool)?
  session : Ref[String?]
  priv beside : Ref[Beside?]
  last_event : Ref[String?]
  retry_ms : Ref[Int32]
  answer : Ref[(async (Json) -> Json?)?]
  priv transport : &@moonfetch.HttpTransport?
}

///|
/// Connect to `url`, an endpoint such as `http://127.0.0.1:12000/mcp`. A stream
/// that does not say how long to wait before coming back is waited on for a
/// second, the browser default for `EventSource`.
pub fn Http::new(
  url : String,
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
    transport: None,
  }
}

///|
/// One message in, one reply out, with the authorization retry around it.
pub impl @client.Transport for Http with fn ask(
  self : Http,
  message : Json,
  on_notification : async (Json) -> Unit,
) -> Json {
  let mut sent = self.exchange(message, on_notification)
  if (sent.status == 401 || sent.status == 403) && self.renew is Some(_) {
    let challenge = sent.challenge.unwrap_or("")
    let renewed = self.renew.unwrap()(sent.status, challenge) catch {
      _ => false
    }
    if renewed {
      sent = self.exchange(message, on_notification)
    }
  }
  sent.reply
}

///|
/// A notification is one POST, with nothing read back beyond the status.
pub impl @client.Transport for Http with fn tell(self : Http, message : Json) -> Unit {
  if self.transport is Some(tr) {
    self.tell_via_transport(tr, message)
    return
  }
  let client = @net.Client::Client(origin_of(self.url)) catch { _ => return }
  defer client.close()
  let response = client.post(
    path_of(self.url),
    @utf8.encode(@moonjson.dumps(message)),
    extra_headers=self.headers_for(message),
  ) catch {
    _ => return
  }
  self.remember_session(response.headers)
  ignore(read_body(client) catch { _ => b"" })
}

///|
/// Open a subscription and hand every message on it to `on_notification` until
/// the server ends the stream.
pub impl @client.Transport for Http with fn listen(
  self : Http,
  message : Json,
  on_notification : async (Json) -> Unit,
) -> Unit {
  if self.transport is Some(tr) {
    self.listen_via_transport(tr, message, on_notification)
    return
  }
  let client = @net.Client::Client(origin_of(self.url)) catch { _ => return }
  defer client.close()
  let headers = self.headers_for(message)
  headers["accept"] = "text/event-stream"
  let response = client.post(
    path_of(self.url),
    @utf8.encode(@moonjson.dumps(message)),
    extra_headers=headers,
  ) catch {
    _ => return
  }
  self.remember_session(response.headers)
  if response.code >= 400 {
    return
  }
  while true {
    let frame = read_frame(client) catch { _ => None }
    guard frame is Some(frame) else { return }
    guard frame.data is Some(text) else { continue }
    let parsed : Json? = Some(@moonjson.loads(text)) catch { _ => None }
    guard parsed is Some(message) else { continue }
    if is_reply(message) {
      return
    }
    self.dispatch(message, on_notification)
  }
}

///|
/// There is nothing kept open between messages: each one opens and closes its
/// own connection.
pub impl @client.Transport for Http with fn close(self : Http) -> Unit {
  match self.beside.val {
    Some(Offered(client)) => client.close()
    _ => ()
  }
  self.beside.val = None
}

///|
/// Where a request the server makes goes.
pub impl @client.Transport for Http with fn answer_with(
  self : Http,
  answer : async (Json) -> Json?,
) -> Unit {
  self.answer.val = Some(answer)
}

///|
/// What one exchange came back with: the status, the challenge if the server
/// sent one, and the reply — a JSON-RPC error object when the status was bad.
priv struct Sent {
  status : Int32
  challenge : String?
  reply : Json
}

///|
/// Post `message` and read what comes back, following an SSE stream to its
/// reply and reopening it once when it closes early.
async fn Http::exchange(
  self : Http,
  message : Json,
  on_notification : async (Json) -> Unit,
) -> Sent {
  if self.transport is Some(tr) {
    return self.exchange_via_transport(tr, message, on_notification)
  }
  // A stateful server sends the questions it has for this client on the one
  // stream it keeps beside the session — the `GET` one. It is opened before the
  // message goes out, because a question asked while no stream is there has
  // nowhere to go.
  let beside = self.beside_stream(message)
  let client = @net.Client::Client(origin_of(self.url)) catch {
    e => return bad_reply(-32603, "\{e}")
  }
  defer client.close()
  let headers = self.headers_for(message)
  let response = client.post(
    path_of(self.url),
    @utf8.encode(@moonjson.dumps(message)),
    extra_headers=headers,
  ) catch {
    e => return bad_reply(-32603, "\{e}")
  }
  let status = response.code
  self.remember_session(response.headers)
  let challenge = header_of(response.headers, "www-authenticate")
  if status >= 400 && status != 200 {
    // A refused request still carries a JSON-RPC error body when the server
    // had one to give, and a bare status when it did not.
    let body = read_body(client) catch { _ => b"" }
    let parsed : Json? = Some(@moonjson.loads(@utf8.decode_lossy(body[:]))) catch {
      _ => None
    }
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
  let streamed = match header_of(response.headers, "content-type") {
    Some(kind) => kind.contains("text/event-stream")
    None => false
  }
  if !streamed {
    let body = read_body(client) catch { _ => b"" }
    let parsed : Json? = Some(@moonjson.loads(@utf8.decode_lossy(body[:]))) catch {
      _ => None
    }
    let reply = match parsed {
      Some(reply) => reply
      None => bad_reply(-32700, "The reply is not JSON").reply
    }
    return { status, challenge, reply, }
  }
  let reply = match beside {
    Some(_) => self.follow_beside(client, beside, on_notification)
    None => self.follow(client, on_notification)
  }
  match reply {
    Some(reply) => { status, challenge, reply, }
    None => self.reopen(on_notification)
  }
}

///|
/// The stream a stateful server keeps beside the session. There is one per
/// session and it stays open — a server refuses a second one — so it is opened
/// the first time it is needed and read a little on each exchange.
