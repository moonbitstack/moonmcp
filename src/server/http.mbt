// Streamable HTTP: one POST per message at one endpoint. A 2026-07-28 request
// mirrors its version, method and name into headers so that intermediaries can
// route without reading the body; the server checks that the two agree before
// it trusts either.
//
// A request that has something to say before its answer — progress reports, a
// log line, or a subscription that stays open — is answered with an SSE stream
// instead of one JSON object. Which of the two a client gets is decided before
// the message is served, from what the request asks for and what it accepts.

///|
/// The server as an ASGI application serving the MCP endpoint at `path`
/// (← FastMCP's `http_app`). Run it with mooncat, or mount it beside a moonapi
/// app.
///
/// Every message is its own POST, answered with one JSON object, or `202` for a
/// notification. This server keeps no session, so `DELETE` answers `405`.
///
/// A 2026-07-28 request that offers a progress token, or that opens a
/// subscription, is answered with `text/event-stream` when the client accepts
/// it: the notifications the handler sends arrive on that stream, and the
/// reply ends it.
///
/// Under the revisions before, a request becomes a stream the moment its handler
/// has something to send, and stays one JSON object when it has nothing. A `GET`
/// that accepts `text/event-stream` opens the stream those revisions hear list
/// changes and subscribed resources on; with no session to tie it to, every such
/// stream hears the updates to anything a client has subscribed to.
///
/// A request whose `Origin` header names another site is refused with `403`, as
/// the transport requires against DNS rebinding. An origin passes when its host
/// is the request's own `Host`, a loopback address, or one listed in `origins`.
///
/// `Host` is checked as well, since a rebound name reaches a local server with a
/// `Host` that is not its own. `hosts` lists the names this server answers to; left
/// out, a server listening on a loopback address answers to loopback names only,
/// and one listening anywhere else takes any. A reverse proxy in front of a
/// loopback listener has to name the public host here.
///
/// `docs` names the path the documentation page is served at, beside the
/// endpoint: a browser opened on it lists what the server offers and calls it,
/// in both eras of the protocol. It is on at `/docs` unless told otherwise, as
/// an API framework's interactive docs are; `docs=None` leaves it off, and a
/// path equal to the endpoint's is ignored. `theme` picks its look, the moonmcp
/// website's by default. The page carries no credentials of its own.
pub fn Server::to_asgi(
  self : Server,
  path~ : String = "/mcp",
  origins~ : Array[String] = [],
  hosts? : Array[String],
  docs~ : String? = Some("/docs"),
  theme~ : @docs.Theme = @docs.theme,
  auth? : @auth.Bearer,
) -> @moonasgi.AsgiApp {
  (scope, receive, send) => {
    match scope {
      Http(hs) => {
        let body = read_body(receive)
        let page = match docs {
          Some(page) if page != path && at_page(hs.path, page) => Some(page)
          _ => None
        }
        match page {
          Some(_) => {
            let (status, headers, payload) = page_reply(
              hs.http_method,
              @docs.page(endpoint=path, theme~),
            )
            send(HttpResponseStart(status~, headers~, trailers=false))
            send(HttpResponseBody(body=payload, more_body=false))
          }
          None =>
            self.over_http(hs, body, path, origins, hosts, send, receive, auth)
        }
      }
      WebSocket(_) => send(WebSocketClose(code=1000, reason=""))
      WebTransport(_) => ()
      Lifespan(_) =>
        while true {
          match receive() {
            LifespanStartup => send(LifespanStartupComplete)
            LifespanShutdown => {
              send(LifespanShutdownComplete)
              break
            }
            _ => break
          }
        }
    }
  }
}

///|
/// Whether `got` names `want`: the path as given, or with a trailing slash, as
/// a browser asks for a directory.
fn at_page(got : String, want : String) -> Bool {
  got == want || got == want + "/"
}

///|
/// The documentation page for `GET`, its headers alone for `HEAD`, and `405`
/// for anything else. It goes out with `no-store`, so that a browser never shows a
/// listing from before the server's registrations changed.
fn page_reply(
  http_method : String,
  page : String,
) -> (Int32, Array[(String, String)], Bytes) {
  let headers = [
    ("content-type", "text/html; charset=utf-8"),
    ("cache-control", "no-store"),
  ]
  match http_method {
    "GET" => (200, headers, @utf8.encode(page))
    "HEAD" => (200, headers, b"")
    _ =>
      (
        405,
        [("allow", "GET, HEAD"), ("content-type", "text/plain; charset=utf-8")],
        b"Method Not Allowed",
      )
  }
}

///|
async fn read_body(receive : @moonasgi.Receive) -> Bytes {
  let out = Buffer()
  while true {
    match receive() {
      HttpRequest(body~, more_body~) => {
        out.write_bytesview(body)
        if !more_body {
          break
        }
      }
      _ => break
    }
  }
  out.to_bytes()
}

///|
async fn Server::over_http(
  self : Server,
  hs : @moonasgi.HttpScope,
  body : Bytes,
  path : String,
  origins : Array[String],
  hosts : Array[String]?,
  send : @moonasgi.Send,
  receive : @moonasgi.Receive,
  auth : @auth.Bearer?,
) -> Unit {
  let plain = [("content-type", "text/plain; charset=utf-8")]
  if hs.path != path && hs.path != path + "/" {
    return reply_json(send, 404, plain, b"Not Found")
  }
  if header(hs.headers, "origin") is Some(origin) &&
    !allowed(origin, header(hs.headers, "host"), origins) {
    return reply_json(send, 403, plain, b"Forbidden")
  }
  if !host_allowed(header(hs.headers, "host"), hosts, hs.server) {
    return reply_json(send, 403, plain, b"Forbidden")
  }
  let listening = hs.http_method == "GET" &&
    accepts_event_stream(hs.headers) &&
    !(header(hs.headers, "mcp-protocol-version") is Some(version) &&
    modern_versions.contains(version))
  if hs.http_method != "POST" && !listening {
    return reply_json(
      send,
      405,
      [("allow", "GET, POST"), ..plain],
      b"Method Not Allowed",
    )
  }
  if !listening {
    guard header(hs.headers, "content-type") is Some(kind) &&
      kind.to_lower().has_prefix("application/json") else {
      return reply_json(send, 415, plain, b"Unsupported Media Type")
    }
  }
  // The token is checked before the body is read: a caller who is not allowed
  // in learns nothing about the request, not even whether it parses.
  let principal = match auth {
    Some(bearer) =>
      match header(hs.headers, "authorization") {
        Some(value) =>
          match bearer.check(value) {
            Ok(principal) => Some(principal)
            Err(reason) => return challenge(send, reason)
          }
        None => return challenge(send, "a bearer token is required")
      }
    None => None
  }
  if listening {
    return self.listen_http(send, receive)
  }
  let message = @moonjson.loads(@utf8.decode_lossy(body[:])) catch {
    _ =>
      return json_reply(
        send,
        400,
        refusal(Json::null(), fail(parse_error, "Parse error")).1,
      )
  }
  if message is Array(_) {
    return json_reply(
      send,
      400,
      refusal(Json::null(), fail(invalid_request, "Batches are not accepted")).1,
    )
  }
  let id = match message {
    Object(m) => m.get("id").unwrap_or(Json::null())
    _ => Json::null()
  }
  let modern = match message {
    Object(m) => m.get("params") is Some(Object(p)) && era_of(p) is Modern(_)
    _ => false
  }
  let refused = if modern {
    self.check_headers(hs.headers, message)
  } else {
    legacy_header(hs.headers, message)
  }
  if refused is Some(f) {
    return json_reply(send, 400, refusal(id, f).1)
  }
  self.serve_http(hs, message, send, principal, modern)
}

///|
/// The status of a reply that goes out as one JSON object.
