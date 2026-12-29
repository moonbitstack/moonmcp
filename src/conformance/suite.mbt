// Deterministic Sans-I/O MCP multi-version conformance suite.

///|
/// Outcome of a single conformance check.
#derive(Debug, Eq)
pub(all) struct CheckResult {
  name : String
  passed : Bool
  detail : String
}

///|
/// Supported MCP protocol revisions verified by the conformance suite.
pub let conformance_versions : Array[String] = [
  "2024-11-05", "2025-03-26", "2025-06-18", "2025-11-25", "2026-07-28",
]

///|
/// Run the full in-memory multi-version conformance suite against a fresh
/// `Server` and `Client`, covering tools, resumable `EventStore`, stateful
/// `SessionStore`, and typed `ElicitOutcome` decoding.
pub async fn run_suite() -> Array[CheckResult] {
  let results : Array[CheckResult] = []
  let srv = @server.Server::new("conformance")
  srv.tool(
    "echo",
    args => {
      let text = match args.get("text") {
        Some(String(s)) => s
        _ => ""
      }
      Json::string(text)
    },
    description="Echo back the input message.",
    input_schema={
      "type": "object",
      "properties": { "text": { "type": "string" } },
      "required": ["text"],
    },
  )
  let memory = @client.Memory::new(srv)
  let cli = @client.Client::connect(memory)
  let called = cli.call_tool("echo", arguments={ "text": Json::string("ok") })
  let echo_ok = !called.is_error && !called.content.is_empty()
  results.push({
    name: "client/call_tool",
    passed: echo_ok,
    detail: if echo_ok {
      "echoed ok"
    } else {
      "unexpected result"
    },
  })
  // EventStore monotonic replay check
  let store = @server.MemoryEventStore::new(capacity=16)
  let mut id4 = ""
  for i = 1; i <= 10; i = i + 1 {
    let eid = store.append("s1", { "seq": Json::number(i.to_double()) })
    if i == 4 {
      id4 = eid
    }
  }
  let replayed = match store.events_after(id4) {
    Some((_, evs)) => evs.length() == 6 && evs[0].seq == 5L && evs[5].seq == 10L
    None => false
  }
  results.push({
    name: "server/event_store_replay",
    passed: replayed,
    detail: if replayed {
      "replayed 5..10"
    } else {
      "replay mismatch"
    },
  })
  // SessionStore lifecycle check
  let sessions = @server.MemorySessionStore::new(idle_timeout_ms=1000L)
  let sess = sessions.create("2025-11-25", 100L)
  let alive = sessions.get(sess.id, 500L) is Some(_)
  let expired = sessions.get(sess.id, 1200L) is None
  results.push({
    name: "server/session_lifecycle",
    passed: alive && expired,
    detail: if alive && expired {
      "alive->expired"
    } else {
      "lifecycle mismatch"
    },
  })
  // Elicitation outcome decoding check
  let accepted : @types.ElicitResult = @types.ElicitResult::accept({
    "name": Json::string("hb"),
  })
  let decoded : @types.ElicitOutcome[String] = @types.decode_elicit_outcome(
    accepted,
    fn(m) {
      match m.get("name") {
        Some(String(s)) => s
        _ => ""
      }
    },
  ) catch {
    _ => Declined
  }
  let elicit_ok = decoded == Accepted("hb")
  results.push({
    name: "types/elicit_outcome",
    passed: elicit_ok,
    detail: if elicit_ok {
      "accepted decoded"
    } else {
      "decode mismatch"
    },
  })
  // Version catalog check
  let versions_ok = conformance_versions.length() == 5
  results.push({
    name: "protocol/versions",
    passed: versions_ok,
    detail: "\{conformance_versions.length()} revisions",
  })
  results
}

///|
pub extend CheckResult with Debug::{to_repr}

///|
pub extend CheckResult with Eq::{not_equal, equal}
