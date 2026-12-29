// Resumable SSE event storage for Streamable HTTP (`Last-Event-ID`).

///|
/// One stored SSE event with its stream id, monotonic sequence number, and
/// JSON-RPC payload.
#derive(Debug, Eq)
pub(all) struct StoredEvent {
  stream_id : String
  event_id : String
  seq : Int64
  payload : Json
}

///|
/// Open contract for persisting and replaying SSE events on reconnect
/// (SEP-1699 resumability). Third parties may plug in Redis or SQL stores.
pub(open) trait EventStore {
  async fn store(Self, stream_id : String, message : Json) -> String
  async fn replay(
    Self,
    last_event_id : String,
    send : async (StoredEvent) -> Unit,
  ) -> String?
}

///|
/// Format an event id combining stream id and monotonic sequence number.
pub fn format_event_id(stream_id : String, seq : Int64) -> String {
  "\{stream_id}:\{seq}"
}

///|
/// Parse an event id back into `(stream_id, seq)`.
pub fn parse_event_id(event_id : String) -> (String, Int64)? {
  match event_id.rev_find(":") {
    None => None
    Some(idx) => {
      let stream_id = event_id[:idx].to_owned()
      let seq_str = event_id[idx + 1:].to_owned()
      let seq = @string.parse_int64(seq_str) catch { _ => return None }
      if stream_id.is_empty() || seq < 0L {
        None
      } else {
        Some((stream_id, seq))
      }
    }
  }
}

///|
/// Format a JSON-RPC message as a resumable SSE frame with an `id:` line.
pub fn sse_event_frame(event_id : String, message : Json) -> String {
  let body = @moonjson.dumps(message)
  "id: \{event_id}\nevent: message\ndata: \{body}\n\n"
}

///|
/// Bounded in-memory `EventStore` backed by a per-stream ring buffer.
struct MemoryEventStore {
  capacity : Int32
  streams : Map[String, Array[StoredEvent]]
  next_seq : Map[String, Int64]
}

///|
/// Create an in-memory event store holding at most `capacity` events per stream.
pub fn MemoryEventStore::new(capacity~ : Int32 = 256) -> MemoryEventStore {
  let cap = if capacity < 1 { 1 } else { capacity }
  { capacity: cap, streams: Map([]), next_seq: Map([]), }
}

///|
/// Append `message` to `stream_id`, returning the assigned monotonic event id.
pub fn MemoryEventStore::append(
  self : MemoryEventStore,
  stream_id : String,
  message : Json,
) -> String {
  let seq = self.next_seq.get(stream_id).unwrap_or(0L) + 1L
  self.next_seq[stream_id] = seq
  let event_id = format_event_id(stream_id, seq)
  let event : StoredEvent = { stream_id, event_id, seq, payload: message, }
  let buf = match self.streams.get(stream_id) {
    Some(existing) => existing
    None => {
      let created : Array[StoredEvent] = []
      self.streams[stream_id] = created
      created
    }
  }
  buf.push(event)
  while buf.length() > self.capacity {
    ignore(buf.remove(0))
  }
  event_id
}

///|
/// Return all events stored after `last_event_id` in strictly increasing order.
pub fn MemoryEventStore::events_after(
  self : MemoryEventStore,
  last_event_id : String,
) -> (String, Array[StoredEvent])? {
  guard parse_event_id(last_event_id) is Some((stream_id, after_seq)) else {
    return None
  }
  guard self.streams.get(stream_id) is Some(buf) else { return None }
  let missed : Array[StoredEvent] = []
  for ev in buf {
    if ev.seq > after_seq {
      missed.push(ev)
    }
  }
  Some((stream_id, missed))
}

///|
/// Drop all buffered events for a stream.
pub fn MemoryEventStore::clear_stream(
  self : MemoryEventStore,
  stream_id : String,
) -> Unit {
  self.streams.remove(stream_id)
  self.next_seq.remove(stream_id)
}

///|
/// Number of events currently buffered across all streams.
pub fn MemoryEventStore::len(self : MemoryEventStore) -> Int32 {
  let mut total = 0
  for _, buf in self.streams {
    total += buf.length()
  }
  total
}

///|
pub impl EventStore for MemoryEventStore with fn store(
  self,
  stream_id : String,
  message : Json,
) -> String {
  self.append(stream_id, message)
}

///|
pub impl EventStore for MemoryEventStore with fn replay(
  self,
  last_event_id : String,
  send : async (StoredEvent) -> Unit,
) -> String? {
  match self.events_after(last_event_id) {
    None => None
    Some((stream_id, events)) => {
      for ev in events {
        send(ev)
      }
      Some(stream_id)
    }
  }
}

///|
pub extend StoredEvent with Debug::{to_repr}

///|
pub extend StoredEvent with Eq::{not_equal, equal}
