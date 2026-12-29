// Stateful Streamable HTTP session lifecycle (`Mcp-Session-Id`).

///|
/// Header carrying the MCP session identifier on stateful transports.
pub let session_header : String = "mcp-session-id"

///|
/// One live stateful MCP session.
#derive(Debug, Eq)
pub(all) struct Session {
  id : String
  protocol_version : String
  created_at_ms : Int64
  mut last_seen_ms : Int64
  mut active : Bool
}

///|
/// Open contract for storing stateful MCP sessions.
pub(open) trait SessionStore {
  fn create(Self, protocol_version : String, now_ms : Int64) -> Session
  fn get(Self, id : String, now_ms : Int64) -> Session?
  fn touch(Self, id : String, now_ms : Int64) -> Bool
  fn delete(Self, id : String) -> Bool
  fn evict_expired(Self, now_ms : Int64) -> Int32
}

///|
/// In-memory stateful session registry with idle timeout eviction.
struct MemorySessionStore {
  idle_timeout_ms : Int64
  sessions : Map[String, Session]
  mut counter : Int64
}

///|
/// Create a session store whose sessions expire after `idle_timeout_ms`.
pub fn MemorySessionStore::new(
  idle_timeout_ms~ : Int64 = 1_800_000L,
) -> MemorySessionStore {
  { idle_timeout_ms, sessions: Map([]), counter: 0L, }
}

///|
/// Number of currently tracked sessions (including any not yet evicted).
pub fn MemorySessionStore::len(self : MemorySessionStore) -> Int32 {
  self.sessions.length()
}

///|
/// Check whether a session has exceeded the idle timeout.
fn MemorySessionStore::is_expired(
  self : MemorySessionStore,
  session : Session,
  now_ms : Int64,
) -> Bool {
  self.idle_timeout_ms > 0L &&
  now_ms - session.last_seen_ms > self.idle_timeout_ms
}

///|
/// Create and register a new active session for `protocol_version`.
pub impl SessionStore for MemorySessionStore with fn create(
  self,
  protocol_version : String,
  now_ms : Int64,
) -> Session {
  self.counter += 1L
  let id = "mcp-\{now_ms}-\{self.counter}"
  let session : Session = {
    id,
    protocol_version,
    created_at_ms: now_ms,
    last_seen_ms: now_ms,
    active: true,
  }
  self.sessions[id] = session
  session
}

///|
/// Look up an active, non-expired session by `id`, removing it if expired.
pub impl SessionStore for MemorySessionStore with fn get(
  self,
  id : String,
  now_ms : Int64,
) -> Session? {
  guard self.sessions.get(id) is Some(session) else { return None }
  if !session.active || self.is_expired(session, now_ms) {
    self.sessions.remove(id)
    return None
  }
  Some(session)
}

///|
/// Refresh `last_seen_ms` for an active session; returns `false` if missing or expired.
pub impl SessionStore for MemorySessionStore with fn touch(
  self,
  id : String,
  now_ms : Int64,
) -> Bool {
  guard self.sessions.get(id) is Some(session) else { return false }
  if !session.active || self.is_expired(session, now_ms) {
    self.sessions.remove(id)
    return false
  }
  session.last_seen_ms = now_ms
  true
}

///|
/// Remove a session by `id`; returns `true` if a session existed.
pub impl SessionStore for MemorySessionStore with fn delete(self, id : String) -> Bool {
  guard self.sessions.get(id) is Some(_) else { return false }
  self.sessions.remove(id)
  true
}

///|
/// Remove all inactive or expired sessions and return how many were dropped.
pub impl SessionStore for MemorySessionStore with fn evict_expired(
  self,
  now_ms : Int64,
) -> Int32 {
  let stale : Array[String] = []
  for id, session in self.sessions {
    if !session.active || self.is_expired(session, now_ms) {
      stale.push(id)
    }
  }
  for id in stale {
    self.sessions.remove(id)
  }
  stale.length()
}

///|
/// Format the initial legacy SSE `endpoint` event pointing clients at the
/// companion `/messages?sessionId=...` POST endpoint.
pub fn legacy_endpoint_event(
  messages_path : String,
  session_id : String,
) -> String {
  "event: endpoint\ndata: \{messages_path}?sessionId=\{session_id}\n\n"
}

///|
pub extend MemorySessionStore with SessionStore::{
  create,
  get,
  touch,
  delete,
  evict_expired,
}

///|
pub extend Session with Debug::{to_repr}

///|
pub extend Session with Eq::{not_equal, equal}
