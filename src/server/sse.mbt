///|
fn status_of(code : Int32?, modern : Bool) -> Int32 {
  match code {
    Some(c) if c == parse_error || c == invalid_request => 400
    Some(c) if modern && c >= unsupported_version && c <= header_mismatch => 400
    Some(c) if modern && c == method_not_found => 404
    _ => 200
  }
}

///|
/// Whether the request has anything to send beside its answer, which is what
/// makes the answer a stream: a progress token, or a subscription that stays
/// open until the client lets go.
fn streams(message : Json) -> Bool {
  match method_of(message) {
    Some(op) if op == @types.method_subscriptions_listen => true
    _ =>
      params_of(message).get("_meta") is Some(Object(meta)) &&
      meta.get("progressToken") is Some(_)
  }
}

///|
/// Whether the client will take an SSE stream: the transport has it list both
/// content types, and this server honours the listing rather than ignoring it.
fn accepts_event_stream(headers : Array[(String, String)]) -> Bool {
  match header(headers, "accept") {
    Some(accept) => accept.contains("text/event-stream")
    None => false
  }
}

///|
let sse_headers : Array[(String, String)] = [
  ("content-type", "text/event-stream"),
  ("cache-control", "no-store"),
  ("x-accel-buffering", "no"),
]

///|
/// Serve one request and send its reply: as one JSON object, or as an SSE stream of the messages its
/// handler sends and then the reply.
///
/// A 2026-07-28 request says in advance which it wants. A request of the revisions before does not,
/// so its stream starts at the first thing there is to send, and one with nothing to send stays a
/// plain reply with a proper status.
///
/// A write that fails means the client has gone; the handler sees that through the context's own
/// notice, which is what closes the connection in this revision, rather than any cancellation message.
async fn Server::serve_http(
  self : Server,
  hs : @moonasgi.HttpScope,
  message : Json,
  send : @moonasgi.Send,
  principal : @auth.Principal?,
  modern : Bool,
) -> Unit {
  let accepts = accepts_event_stream(hs.headers)
  let eager = modern && accepts && streams(message)
  let can_stream = eager || (accepts && !modern)
  let mut started = false
  let mut alive = true
  let begin = async fn() {
    if !started {
      started = true
      send(HttpResponseStart(status=200, headers=sse_headers, trailers=false))
    }
  }
  if eager {
    begin()
  }
  let frame = async fn(out : Json) {
    if !can_stream || !alive {
      return
    }
    begin() catch {
      _ => {
        alive = false
        return
      }
    }
    send(HttpResponseBody(body=@utf8.encode(sse_frame(out)), more_body=true)) catch {
      _ => alive = false
    }
  }
  let channel = Channel::new(
    emit=frame,
    headers=header_map(hs.headers),
    gone=fn() { !alive },
    subject?=principal.bind(principal => principal.subject),
    claims=principal.map(principal => principal.claims).unwrap_or(Map([])),
    asks=can_stream && !modern,
  )
  let answer : (Int32?, Json)? = match method_of(message) {
    Some(op) if eager && op == @types.method_subscriptions_listen =>
      match request_id_of(message) {
        Some(id) => {
          self.serve_subscription(id, params_of(message), channel) catch {
            _ => ()
          }
          let closed : Json = {
            "jsonrpc": "2.0",
            "id": id,
            "result": subscription_closed_result(id),
          }
          Some((None, closed))
        }
        None => None
      }
    _ => self.answer(message, channel~)
  }
  if started {
    if answer is Some((_, reply)) {
      frame(reply) catch {
        _ => ()
      }
    }
    send(HttpResponseBody(body=b"", more_body=false)) catch {
      _ => ()
    }
  } else {
    match answer {
      None => reply_json(send, 202, [], b"")
      Some((code, reply)) => json_reply(send, status_of(code, modern), reply)
    }
  }
}

///|
/// The `GET` stream of the revisions before 2026-07-28: every list change, and updates to subscribed
/// resources, until the client goes away. Only that going away ends it, so a task sits waiting for
/// the transport to say so.
async fn Server::listen_http(
  self : Server,
  send : @moonasgi.Send,
  receive : @moonasgi.Receive,
) -> Unit {
  send(HttpResponseStart(status=200, headers=sse_headers, trailers=false))
  self.asks_made += 1
  let key = "listen-\{self.asks_made}"
  let queue = self.watch_legacy(key)
  defer self.unwatch(key)
  @async.with_task_group(async fn(group : @async.TaskGroup[Unit]) {
    group.spawn_bg(no_wait=true, allow_failure=true, async fn() {
      while !(receive() is HttpDisconnect) {

      }
      ignore(queue.try_put(Json::null()) catch { _ => false })
    })
    while queue.get() is (Object(_) as out) {
      send(HttpResponseBody(body=@utf8.encode(sse_frame(out)), more_body=true)) catch {
        _ => break
      }
    }
  })
  send(HttpResponseBody(body=b"", more_body=false)) catch {
    _ => ()
  }
}

///|
/// The answer to a request whose token is missing or does not verify: `401`
/// with the challenge RFC 6750 asks for, and nothing of the request in it.
async fn challenge(send : @moonasgi.Send, reason : String) -> Unit {
  let header = "Bearer realm=\"mcp\", error=\"invalid_token\", " +
    "error_description=\"" +
    reason +
    "\""
  reply_json(
    send,
    401,
    [
      ("www-authenticate", header),
      ("content-type", "text/plain; charset=utf-8"),
    ],
    b"",
  )
}

///|
/// One server-sent event carrying `message`. The stream serves JSON-RPC
/// messages only, so the event name is fixed and no id is set: streams are not
/// resumed.
fn sse_frame(message : Json) -> String {
  "event: message\ndata: " + @moonjson.dumps(message) + "\n\n"
}

///|
/// Every header a request carried, keyed in lower case, as a handler reads
/// them from its context.
fn header_map(headers : Array[(String, String)]) -> Map[String, String] {
  let map : Map[String, String] = Map([])
  for pair in headers {
    map[pair.0] = pair.1
  }
  map
}

///|
async fn reply_json(
  send : @moonasgi.Send,
  status : Int32,
  headers : Array[(String, String)],
  body : Bytes,
) -> Unit {
  send(HttpResponseStart(status~, headers~, trailers=false))
  send(HttpResponseBody(body~, more_body=false))
}

///|
/// A JSON body with its status.
async fn json_reply(
  send : @moonasgi.Send,
  status : Int32,
  reply : Json,
) -> Unit {
  reply_json(
    send,
    status,
    [("content-type", "application/json")],
    @utf8.encode(@moonjson.dumps(reply)),
  )
}

///|
/// The first header named `name`; ASGI carries names in lower case.
fn header(headers : Array[(String, String)], name : String) -> String? {
  headers.iter().find_first(h => h.0 == name).map(h => h.1)
}

///|
/// Whether `origin` may call: the same host the request was sent to, a
/// loopback address, or one of `origins`.
