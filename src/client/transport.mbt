// What a client needs from a connection: one message in, one reply out, with
// the notifications that arrive in between handed somewhere, and a stream for
// the messages that never end.

///|
/// A connection that carries JSON-RPC messages. Implement it to reach a server
/// this library does not speak to itself; the three that ship here are
/// `Memory`, `Lines` and `Http`.
///
/// The trait is open: a transport only has to move messages and say which
/// reply belongs to which request, and answer the requests the server makes in
/// the middle of one of ours. Everything a client does with them — versioning,
/// capabilities, the shape of a call — stays in `Client`.
pub(open) trait Transport {
  /// Send one request and give back its reply. A notification that arrives
  /// before the reply is handed to `on_notification` rather than kept: it
  /// belongs to the request in flight.
  async fn ask(Self, message : Json, on_notification : async (Json) -> Unit) -> Json
  /// Send one message that gets no reply.
  async fn tell(Self, message : Json) -> Unit
  /// Open a subscription, handing every notification to `on_notification`
  /// until the server ends it or the connection goes.
  async fn listen(Self, message : Json, on_notification : async (Json) -> Unit) -> Unit
  /// Let go of the connection. It carries nothing afterwards.
  async fn close(Self) -> Unit
  /// Where a request the server makes while one of ours is in flight goes: the
  /// answer travels back the way the question came. A transport that cannot
  /// carry one leaves this alone, and such a request is handed on as a
  /// notification nobody answers.
  fn answer_with(Self, answer : async (Json) -> Json?) -> Unit
}

///|
/// A transport that reaches a server in the same program, with no wire
/// between them: what an editor, a test or an embedded agent uses.
pub struct Memory {
  server : @server.Server
  answer : Ref[(async (Json) -> Json?)?]
}

///|
/// Reach `server` directly. Its handlers see no headers and no client
/// identity, since nothing carried the message.
pub fn Memory::new(server : @server.Server) -> Memory {
  { server, answer: Ref(None), }
}

///|
/// Ask the server in this program. Nothing carried the message, so its
/// handlers see no headers and no client identity.
///
/// A question the server puts to the client inside a handler travels out
/// through the same channel and comes back the same way, which is what makes
/// sampling and elicitation work with no wire at all.
pub impl Transport for Memory with fn ask(
  self : Memory,
  message : Json,
  on_notification : async (Json) -> Unit,
) -> Json {
  let channel = channel_of(self, on_notification)
  match self.server.handle_with(message, channel~) {
    Some(reply) => reply
    None =>
      // A request always has an answer; a notification reaching here was
      // asked for one by a caller that should have used `tell`.
      {
        "jsonrpc": "2.0",
        "id": Json::null(),
        "error": {
          "code": Json::number(-32600.0),
          "message": Json::string("Notifications get no reply"),
        },
      }
  }
}

///|
/// Hand a notification to the server; nothing comes back.
pub impl Transport for Memory with fn tell(self : Memory, message : Json) -> Unit {
  let channel = channel_of(self, fn(_) { () })
  ignore(self.server.handle_with(message, channel~) catch { _ => None })
}

///|
/// Open a subscription on the server and hand its notifications on until
/// the stream ends.
pub impl Transport for Memory with fn listen(
  self : Memory,
  message : Json,
  on_notification : async (Json) -> Unit,
) -> Unit {
  let id = @server.request_id_of(message).unwrap_or(Json::null())
  let channel = channel_of(self, on_notification)
  self.server.serve_subscription(id, @server.params_of(message), channel) catch {
    _ => ()
  }
}

///|
/// Nothing to let go: the server is in this process.
pub impl Transport for Memory with fn close(_self : Memory) -> Unit {
  ()
}

///|
/// Keep `answer` as the place the server's questions go.
pub impl Transport for Memory with fn answer_with(
  self : Memory,
  answer : async (Json) -> Json?,
) -> Unit {
  self.answer.val = Some(answer)
}

///|
/// A channel over the server in this program: what a handler sends goes to
/// `on_notification`, except that a request goes to the client's answerer and
/// its answer goes back into the server, which is waiting for it.
fn channel_of(
  memory : Memory,
  on_notification : async (Json) -> Unit,
) -> @server.Channel {
  @server.Channel::new(
    emit=async fn(out) {
      if @server.request_id_of(out) is Some(_) &&
        @server.method_of(out) is Some(_) {
        match memory.answer.val {
          Some(answer) => {
            let reply = answer(out) catch { _ => None }
            match reply {
              Some(reply) =>
                ignore(
                  memory.server.handle_with(
                    reply,
                    channel=@server.Channel::quiet(),
                  ) catch {
                    _ => None
                  },
                )
              None => on_notification(out)
            }
          }
          None => on_notification(out)
        }
      } else {
        on_notification(out)
      }
    },
    headers=Map([]),
    // The answer comes back through this very channel, so a handler may ask
    // the client something and wait for it.
    asks=true,
    gone=fn() { false },
  )
}
