// Browser WebMcp transport: wraps any `postMessage`-style bidirectional JS/Wasm
// host channel as a standard MCP `Transport` with zero server required.

///|
/// Message-channel adapter enabling pure in-browser / iframe / WebWorker MCP
/// communication without HTTP or stdio sockets.
pub struct PostMessage {
  send_fn : async (Json) -> Unit
  recv_fn : async () -> Json?
  answer : Ref[(async (Json) -> Json?)?]
}

///|
/// Create a [`PostMessage`] transport over caller-supplied `send` and `recv`
/// hooks (e.g. `window.postMessage`, `MessagePort`, or an in-memory queue).
pub fn PostMessage::new(
  send~ : async (Json) -> Unit,
  recv~ : async () -> Json?,
) -> PostMessage {
  { send_fn: send, recv_fn: recv, answer: Ref(None), }
}

///|
/// Send a JSON-RPC request frame over `send` and wait for the matching reply.
pub impl Transport for PostMessage with fn ask(
  self : PostMessage,
  message : Json,
  on_notification : async (Json) -> Unit,
) -> Json {
  (self.send_fn)(message)
  while true {
    match (self.recv_fn)() {
      None =>
        return error_reply(
          @server.request_id_of(message).unwrap_or(Json::null()),
          -32603,
          "WebMcp channel closed before reply",
        )
      Some(incoming) =>
        if @server.method_of(incoming) is Some(_) {
          if @server.request_id_of(incoming) is Some(_) {
            match self.answer.val {
              Some(ans) =>
                match (ans(incoming) catch { _ => None }) {
                  Some(reply) => (self.send_fn)(reply)
                  None => on_notification(incoming)
                }
              None => on_notification(incoming)
            }
          } else {
            on_notification(incoming)
          }
        } else {
          return incoming
        }
    }
  }
  error_reply(Json::null(), -32603, "WebMcp unreachable")
}

///|
/// Send a JSON-RPC notification frame without waiting for a response.
pub impl Transport for PostMessage with fn tell(
  self : PostMessage,
  message : Json,
) -> Unit {
  (self.send_fn)(message)
}

///|
/// Send a request frame and forward subsequent incoming frames to `on_notification`.
pub impl Transport for PostMessage with fn listen(
  self : PostMessage,
  message : Json,
  on_notification : async (Json) -> Unit,
) -> Unit {
  (self.send_fn)(message)
  while true {
    match (self.recv_fn)() {
      Some(msg) => on_notification(msg)
      None => break
    }
  }
}

///|
/// Close the transport (no-op for caller-owned message channels).
pub impl Transport for PostMessage with fn close(_self : PostMessage) -> Unit {
  ()
}

///|
/// Register a handler answering server-initiated JSON-RPC requests arriving on this channel.
pub impl Transport for PostMessage with fn answer_with(
  self : PostMessage,
  answer : async (Json) -> Json?,
) -> Unit {
  self.answer.val = Some(answer)
}

///|
pub extend PostMessage with Transport::{ask, tell, listen, close, answer_with}
