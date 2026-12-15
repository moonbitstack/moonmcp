///|
fn header_val(headers : Array[(String, String)], name : String) -> String? {
  let want = name.to_lower()
  for pair in headers {
    if pair.0.to_lower() == want {
      return Some(pair.1)
    }
  }
  None
}

///|
fn json_err_code(j : Json) -> Double? {
  match j {
    Object(obj) =>
      match obj.get("error") {
        Some(Object(err)) =>
          match err.get("code") {
            Some(Number(n, ..)) => Some(n)
            _ => None
          }
        _ => None
      }
    _ => None
  }
}

///|
fn mock_response(
  status : Int32,
  reason : String,
  headers : Array[(String, String)],
  body : String,
) -> @moonfetch.Response {
  {
    status,
    reason,
    version: "HTTP/1.1",
    headers,
    url: "http://mock.local/mcp",
    body: @utf8.encode(body),
  }
}

///|
async test "Http::with_transport handles JSON POST, headers, session persistence, and tell" {
  let seen_sessions : Array[String?] = []
  let seen_methods : Array[String?] = []
  let seen_names : Array[String?] = []
  let mock = @moonfetch.MockTransport::new(req => {
    seen_sessions.push(header_val(req.headers, "mcp-session-id"))
    seen_methods.push(header_val(req.headers, "mcp-method"))
    seen_names.push(header_val(req.headers, "mcp-name"))
    assert_eq(header_val(req.headers, "authorization"), Some("Bearer tok-1"))
    assert_eq(
      header_val(req.headers, "mcp-protocol-version"),
      Some("2026-07-28"),
    )
    mock_response(
      200,
      "OK",
      [("content-type", "application/json"), ("mcp-session-id", "sess-abc")],
      "{\"jsonrpc\":\"2.0\",\"id\":1,\"result\":{\"ok\":true}}",
    )
  })
  let http = Http::with_transport("http://mock.local/mcp", mock, token=fn() {
    Some("tok-1")
  })
  let tr : &@client.Transport = http
  let reply = tr.ask(
    {
      "jsonrpc": "2.0",
      "id": 1,
      "method": "tools/call",
      "params": { "name": "echo" },
    },
    fn(_) { () },
  )
  assert_eq(reply, { "jsonrpc": "2.0", "id": 1, "result": { "ok": true } })
  tr.tell({ "jsonrpc": "2.0", "method": "notifications/initialized" })
  assert_eq(seen_sessions, [None, Some("sess-abc")])
  assert_eq(seen_methods, [
    Some("tools/call"),
    Some("notifications/initialized"),
  ])
  assert_eq(seen_names, [Some("echo"), None])
  tr.close()
}

///|
async test "Http::with_transport streams SSE notifications, server requests via answer_with, and reply" {
  let posted_answers : Array[Json] = []
  let mock = @moonfetch.MockTransport::new(req => {
    match req.body {
      Bytes(raw) => {
        let parsed = @moonjson.loads(
          @utf8.decode_lossy(raw[:]),
          @moonjson.strict,
        )
        if is_reply(parsed) {
          posted_answers.push(parsed)
          return mock_response(202, "Accepted", [], "")
        }
      }
      _ => ()
    }
    let sse_body = "data: {\"jsonrpc\":\"2.0\",\"method\":\"notifications/progress\",\"params\":{\"p\":1}}\n\n" +
      "data: {\"jsonrpc\":\"2.0\",\"id\":99,\"method\":\"roots/list\"}\n\n" +
      "data: {\"jsonrpc\":\"2.0\",\"id\":2,\"result\":{\"done\":true}}\n\n"
    mock_response(
      200,
      "OK",
      [("content-type", "text/event-stream"), ("mcp-session-id", "sess-sse")],
      sse_body,
    )
  })
  let http = Http::with_transport("http://mock.local/mcp", mock)
  let tr : &@client.Transport = http
  tr.answer_with(fn(q) {
    let id = match q {
      Object(obj) => obj.get("id").unwrap_or(Json::null())
      _ => Json::null()
    }
    Some({ "jsonrpc": "2.0", "id": id, "result": { "roots": [] } })
  })
  let notes : Array[Json] = []
  let reply = tr.ask({ "jsonrpc": "2.0", "id": 2, "method": "tools/list" }, fn(
    n,
  ) {
    notes.push(n)
  })
  assert_eq(notes.length(), 1)
  assert_eq(posted_answers.length(), 1)
  assert_eq(reply, { "jsonrpc": "2.0", "id": 2, "result": { "done": true } })
}

///|
async test "Http::with_transport resumes SSE via GET with Last-Event-ID and mcp-session-id (SEP-1699)" {
  let methods : Array[@method.Method] = []
  let last_ids : Array[String?] = []
  let sessions : Array[String?] = []
  let mock = @moonfetch.MockTransport::new(fn(req) {
    methods.push(req.method_)
    last_ids.push(header_val(req.headers, "last-event-id"))
    sessions.push(header_val(req.headers, "mcp-session-id"))
    match req.method_ {
      Post =>
        mock_response(
          200,
          "OK",
          [
            ("content-type", "text/event-stream"),
            ("mcp-session-id", "sess-sep"),
          ],
          "id: ev-42\nretry: 0\n\n",
        )
      Get =>
        mock_response(
          200,
          "OK",
          [("content-type", "text/event-stream")],
          "data: {\"jsonrpc\":\"2.0\",\"id\":3,\"result\":{\"resumed\":true}}\n\n",
        )
      _ => mock_response(405, "Method Not Allowed", [], "")
    }
  })
  let http = Http::with_transport("http://mock.local/mcp", mock)
  let tr : &@client.Transport = http
  let reply = tr.ask(
    {
      "jsonrpc": "2.0",
      "id": 3,
      "method": "tools/call",
      "params": { "name": "slow" },
    },
    fn(_) { () },
  )
  assert_eq(reply, { "jsonrpc": "2.0", "id": 3, "result": { "resumed": true } })
  assert_eq(methods, [@method.Method::Post, @method.Method::Get])
  assert_eq(last_ids, [None, Some("ev-42")])
  assert_eq(sessions, [None, Some("sess-sep")])
}

///|
async test "Http::with_transport renews bearer token on 401 and retries" {
  let tokens : Array[String?] = []
  let current = Ref("expired")
  let renewed_calls : Array[(Int32, String)] = []
  let mock = @moonfetch.MockTransport::new(fn(req) {
    let auth = header_val(req.headers, "authorization")
    tokens.push(auth)
    if auth == Some("Bearer expired") {
      mock_response(
        401,
        "Unauthorized",
        [("www-authenticate", "Bearer realm=\"mcp\"")],
        "",
      )
    } else {
      mock_response(
        200,
        "OK",
        [("content-type", "application/json")],
        "{\"jsonrpc\":\"2.0\",\"id\":4,\"result\":{\"authed\":true}}",
      )
    }
  })
  let http = Http::with_transport(
    "http://mock.local/mcp",
    mock,
    token=fn() { Some(current.val) },
    renew=fn(status, challenge) {
      renewed_calls.push((status, challenge))
      current.val = "fresh"
      true
    },
  )
  let tr : &@client.Transport = http
  let reply = tr.ask({ "jsonrpc": "2.0", "id": 4, "method": "ping" }, fn(_) {
    ()
  })
  assert_eq(reply, { "jsonrpc": "2.0", "id": 4, "result": { "authed": true } })
  assert_eq(renewed_calls, [(401, "Bearer realm=\"mcp\"")])
  assert_eq(tokens, [Some("Bearer expired"), Some("Bearer fresh")])
}

///|
async test "Http::with_transport handles listen subscriptions and HTTP/JSON error shapes" {
  let mock = @moonfetch.MockTransport::new(fn(req) {
    let body_str = match req.body {
      Bytes(b) => @utf8.decode_lossy(b[:])
      _ => ""
    }
    if body_str.contains("listen_sub") {
      mock_response(
        200,
        "OK",
        [("content-type", "text/event-stream")],
        "data: {\"jsonrpc\":\"2.0\",\"method\":\"notifications/updated\"}\n\n" +
        "data: {\"jsonrpc\":\"2.0\",\"id\":5,\"result\":{}}\n\n",
      )
    } else if body_str.contains("bad_json") {
      mock_response(
        200,
        "OK",
        [("content-type", "application/json")],
        "not-json",
      )
    } else if body_str.contains("rpc_400") {
      mock_response(
        400,
        "Bad Request",
        [("content-type", "application/json")],
        "{\"jsonrpc\":\"2.0\",\"id\":6,\"error\":{\"code\":-32602,\"message\":\"bad params\"}}",
      )
    } else {
      mock_response(500, "Server Error", [], "")
    }
  })
  let http = Http::with_transport("http://mock.local/mcp", mock)
  let tr : &@client.Transport = http
  let sub_notes : Array[Json] = []
  tr.listen({ "jsonrpc": "2.0", "id": 5, "method": "listen_sub" }, fn(n) {
    sub_notes.push(n)
  })
  assert_eq(sub_notes.length(), 1)

  let r_bad_json = tr.ask({ "jsonrpc": "2.0", "id": 6, "method": "bad_json" }, fn(
    _,
  ) {
    ()
  })
  assert_eq(json_err_code(r_bad_json), Some(-32700.0))

  let r_400 = tr.ask({ "jsonrpc": "2.0", "id": 6, "method": "rpc_400" }, fn(_) {
    ()
  })
  assert_eq(json_err_code(r_400), Some(-32602.0))

  let r_500 = tr.ask({ "jsonrpc": "2.0", "id": 7, "method": "boom" }, fn(_) {
    ()
  })
  assert_eq(json_err_code(r_500), Some(-32603.0))
}
