// WebSocket full-duplex JSON-RPC transport adapter for MCP clients.

///|
/// Client transport speaking JSON-RPC text frames over any full-duplex
/// WebSocket frame pair (`send_text` / `recv_text`).
pub struct Ws {
  send_text : async (String) -> Unit
  recv_text : async () -> String?
  close_fn : async () -> Unit
  answer : Ref[(async (Json) -> Json?)?]
}

///|
/// Construct a [`Ws`] MCP transport over a WebSocket frame pair.
pub fn Ws::new(
  send~ : async (String) -> Unit,
  recv~ : async () -> String?,
  close~ : async () -> Unit = () => (),
) -> Ws {
  { send_text: send, recv_text: recv, close_fn: close, answer: Ref(None), }
}

///|
/// Serialize and send a JSON-RPC request frame and wait for the matching reply.
pub impl Transport for Ws with fn ask(
  self : Ws,
  message : Json,
  on_notification : async (Json) -> Unit,
) -> Json {
  (self.send_text)(@moonjson.dumps(message))
  while true {
    match (self.recv_text)() {
      None =>
        return error_reply(
          @server.request_id_of(message).unwrap_or(Json::null()),
          -32603,
          "WebSocket closed before reply",
        )
      Some(raw) => {
        let parsed = @moonjson.loads(raw, @moonjson.strict) catch {
          _ => continue
        }
        if @server.method_of(parsed) is Some(_) {
          if @server.request_id_of(parsed) is Some(_) {
            match self.answer.val {
              Some(ans) =>
                match (ans(parsed) catch { _ => None }) {
                  Some(reply) => (self.send_text)(@moonjson.dumps(reply))
                  None => on_notification(parsed)
                }
              None => on_notification(parsed)
            }
          } else {
            on_notification(parsed)
          }
        } else {
          return parsed
        }
      }
    }
  }
  error_reply(Json::null(), -32603, "WebSocket unreachable")
}

///|
/// Serialize and send a JSON-RPC notification frame without waiting for a reply.
pub impl Transport for Ws with fn tell(self : Ws, message : Json) -> Unit {
  (self.send_text)(@moonjson.dumps(message))
}

///|
/// Send a request frame and stream subsequent incoming JSON-RPC frames to `on_notification`.
pub impl Transport for Ws with fn listen(
  self : Ws,
  message : Json,
  on_notification : async (Json) -> Unit,
) -> Unit {
  (self.send_text)(@moonjson.dumps(message))
  while true {
    match (self.recv_text)() {
      None => break
      Some(raw) => {
        let parsed = @moonjson.loads(raw, @moonjson.strict) catch {
          _ => continue
        }
        on_notification(parsed)
      }
    }
  }
}

///|
/// Invoke the configured WebSocket close callback.
pub impl Transport for Ws with fn close(self : Ws) -> Unit {
  (self.close_fn)()
}

///|
/// Register a handler answering server-initiated JSON-RPC requests arriving on this socket.
pub impl Transport for Ws with fn answer_with(
  self : Ws,
  answer : async (Json) -> Json?,
) -> Unit {
  self.answer.val = Some(answer)
}

///|
pub extend Ws with Transport::{ask, tell, listen, close, answer_with}
