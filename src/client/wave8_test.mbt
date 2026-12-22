///|
async test "PostMessage and Ws transports exchange JSON-RPC messages and close cleanly" {
  let inbox : Array[Json] = []
  let outbox : Array[Json] = [
    {
      "jsonrpc": Json::string("2.0"),
      "id": Json::number(1.0),
      "result": Json::object({}),
    },
  ]
  let pm = @client.PostMessage::new(send=fn(msg) { inbox.push(msg) }, recv=fn() {
    if outbox.is_empty() {
      None
    } else {
      Some(outbox.remove(0))
    }
  })
  let reply = @client.Transport::ask(
    pm,
    {
      "jsonrpc": Json::string("2.0"),
      "id": Json::number(1.0),
      "method": Json::string("ping"),
    },
    fn(_) { () },
  )
  assert_eq(inbox.length(), 1)
  assert_true(reply is Object(m) && m.contains("result"))

  let ws_sent : Array[String] = []
  let ws_recv : Array[String] = [
    "{\"jsonrpc\":\"2.0\",\"id\":2,\"result\":{\"ok\":true}}",
  ]
  let ws = @client.Ws::new(send=fn(text) { ws_sent.push(text) }, recv=fn() {
    if ws_recv.is_empty() {
      None
    } else {
      Some(ws_recv.remove(0))
    }
  })
  let ws_reply = @client.Transport::ask(
    ws,
    {
      "jsonrpc": Json::string("2.0"),
      "id": Json::number(2.0),
      "method": Json::string("ping"),
    },
    fn(_) { () },
  )
  assert_eq(ws_sent.length(), 1)
  assert_true(ws_reply is Object(m) && m.contains("result"))
  @client.Transport::close(ws)
}
