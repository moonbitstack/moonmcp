///|
async fn Http::beside_stream(self : Http, message : Json) -> @net.Client? {
  guard !is_initialize(message) && self.session.val is Some(_) else {
    return None
  }
  match self.beside.val {
    Some(Offered(client)) => Some(client)
    Some(Absent) => None
    None => {
      let opened = self.open_beside(message)
      match opened {
        Some(client) => self.beside.val = Some(Offered(client))
        None => self.beside.val = Some(Absent)
      }
      opened
    }
  }
}

///|
/// Whether a `GET` was offered for this session: kept, refused, or not asked
/// yet.
priv enum Beside {
  Offered(@net.Client)
  Absent
}

///|
/// Open the stream a stateful server keeps beside the session. The body is left
/// unread: the caller reads it beside the answer.
async fn Http::open_beside(self : Http, message : Json) -> @net.Client? {
  ignore(message)
  let client = @net.Client::Client(origin_of(self.url)) catch {
    _ => return None
  }
  let headers : @net.Headers = {
    "accept": "text/event-stream",
    "mcp-protocol-version": self.version,
  }
  match self.session.val {
    Some(session) => headers["mcp-session-id"] = session
    None => ()
  }
  match (self.token)() {
    Some(token) => headers["authorization"] = "Bearer " + token
    None => ()
  }
  let response = client.get(path_of(self.url), extra_headers=headers) catch {
    _ => {
      client.close()
      return None
    }
  }
  let streamed = match header_of(response.headers, "content-type") {
    Some(kind) => kind.contains("text/event-stream")
    None => false
  }
  if response.code != 200 || !streamed {
    client.close()
    return None
  }
  Some(client)
}

///|
/// Read the answer on the message's own stream while a task reads the stream
/// beside the session: a question from the server arrives on the latter, and
/// the answer to it has to go back before the former can finish.
async fn Http::follow_beside(
  self : Http,
  client : @net.Client,
  beside : @net.Client?,
  on_notification : async (Json) -> Unit,
) -> Json? {
  guard beside is Some(beside) else {
    return self.follow(client, on_notification)
  }
  let answer : Ref[Json?] = Ref(None)
  @async.with_task_group(async fn(group) {
    group.spawn_bg(no_wait=true, allow_failure=true, () => {
      self.read_beside(beside, on_notification)
    })
    answer.val = self.follow(client, on_notification)
  })
  answer.val
}

///|
/// Read the stream beside the session until it closes or this task is
/// cancelled, answering whatever the server asks on it.
async fn Http::read_beside(
  self : Http,
  client : @net.Client,
  on_notification : async (Json) -> Unit,
) -> Unit {
  while true {
    let frame = read_frame(client) catch { _ => break }
    guard frame is Some(frame) else { break }
    self.remember_frame(frame)
    guard frame.data is Some(text) else { continue }
    let parsed : Json? = Some(@moonjson.loads(text)) catch { _ => None }
    guard parsed is Some(message) else { continue }
    if is_reply(message) {
      // An answer to a question this side asked; its caller is elsewhere.
      continue
    }
    self.dispatch(message, on_notification)
  }
  // The stream is over: the next exchange opens another one.
  self.beside.val = None
}

///|
/// Whether `message` is the handshake, which is what brings a session into
/// being: there is no stream beside one yet.
fn is_initialize(message : Json) -> Bool {
  match @server.method_of(message) {
    Some("initialize") => true
    _ => false
  }
}

///|
/// Read an SSE stream until the reply arrives; `None` when the stream ends
/// first, which is the server saying to come back.
async fn Http::follow(
  self : Http,
  client : @net.Client,
  on_notification : async (Json) -> Unit,
) -> Json? {
  while true {
    let frame = read_frame(client) catch { _ => None }
    guard frame is Some(frame) else { return None }
    self.remember_frame(frame)
    guard frame.data is Some(text) else { continue }
    let parsed : Json? = Some(@moonjson.loads(text)) catch { _ => None }
    guard parsed is Some(message) else { continue }
    if is_reply(message) {
      return Some(message)
    }
    self.dispatch(message, on_notification)
  }
  None
}

///|
/// Come back for the reply the stream did not carry: wait what the stream asked
/// for, `GET` the endpoint with `Last-Event-ID`, and read on.
async fn Http::reopen(
  self : Http,
  on_notification : async (Json) -> Unit,
) -> Sent {
  @async.sleep(self.retry_ms.val)
  let client = @net.Client::Client(origin_of(self.url)) catch {
    e => return bad_reply(-32603, "\{e}")
  }
  defer client.close()
  let headers : @net.Headers = {
    "accept": "text/event-stream",
    "mcp-protocol-version": self.version,
  }
  match (self.token)() {
    Some(token) => headers["authorization"] = "Bearer " + token
    None => ()
  }
  match self.last_event.val {
    Some(id) => headers["last-event-id"] = id
    None => ()
  }
  match self.session.val {
    Some(session) => headers["mcp-session-id"] = session
    None => ()
  }
  let response = client.get(path_of(self.url), extra_headers=headers) catch {
    e => return bad_reply(-32603, "\{e}")
  }
  self.remember_session(response.headers)
  let mut reply : Json? = None
  while reply is None {
    let frame = read_frame(client) catch { _ => None }
    guard frame is Some(frame) else { break }
    self.remember_frame(frame)
    guard frame.data is Some(text) else { continue }
    let parsed : Json? = Some(@moonjson.loads(text)) catch { _ => None }
    guard parsed is Some(message) else { continue }
    if is_reply(message) {
      reply = Some(message)
    } else {
      self.dispatch(message, on_notification)
    }
  }
  match reply {
    Some(reply) => { status: 200, challenge: None, reply, }
    None => bad_reply(-32603, "The stream ended without a reply")
  }
}

///|
/// Keep what a reconnection needs to know: the last event's id, and how long
/// the server asked to be left alone.
fn Http::remember_frame(self : Http, frame : Frame) -> Unit {
  match frame.id {
    Some(id) => self.last_event.val = Some(id)
    None => ()
  }
  match frame.retry {
    Some(ms) => self.retry_ms.val = ms
    None => ()
  }
}

///|
/// Hand a message from a stream to the client when it asks something, and to
/// `on_notification` otherwise.
async fn Http::dispatch(
  self : Http,
  message : Json,
  on_notification : async (Json) -> Unit,
) -> Unit {
  guard @server.request_id_of(message) is Some(_) &&
    @server.method_of(message) is Some(_) else {
    on_notification(message)
    return
  }
  match self.answer.val {
    Some(answer) => {
      let reply = answer(message) catch { _ => None }
      match reply {
        Some(reply) => self.reply_with(reply)
        None => on_notification(message)
      }
    }
    None => on_notification(message)
  }
}

///|
/// Send a reply the server asked for on the same endpoint.
