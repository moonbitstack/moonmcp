// Full-duplex WebSocket frame dispatch loop for an MCP `Server`.

///|
/// Serve MCP JSON-RPC text frames over a full-duplex WebSocket frame pair
/// (`recv` / `send`). Notifications emitted inside handlers travel immediately
/// over `send`.
pub async fn Server::serve_ws(
  self : Server,
  recv~ : async () -> String?,
  send~ : async (String) -> Unit,
  headers~ : Map[String, String] = Map([]),
) -> Unit {
  let channel = Channel::new(
    emit=async fn(out) { send(@moonjson.dumps(out)) },
    headers~,
    gone=fn() { false },
    asks=false,
  )
  while true {
    match recv() {
      None => break
      Some(raw) => {
        let parsed = @moonjson.loads(raw, @moonjson.strict) catch {
          _ => {
            send(
              @moonjson.dumps({
                "jsonrpc": Json::string("2.0"),
                "id": Json::null(),
                "error": {
                  "code": Json::number(-32700.0),
                  "message": Json::string("Parse error"),
                },
              }),
            )
            continue
          }
        }
        match (self.handle_with(parsed, channel~) catch { _ => None }) {
          Some(reply) => send(@moonjson.dumps(reply))
          None => ()
        }
      }
    }
  }
}
