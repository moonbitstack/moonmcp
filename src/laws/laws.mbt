///|
/// Clamp a requested page size into the valid MCP pagination window `[1, 500]`.
pub fn clamp_page_limit(
  limit : Int32,
) -> Int32 where {
  proof_ensure: r => valid_page_limit(r),
} {
  if limit < 1 {
    1
  } else if limit > 500 {
    500
  } else {
    limit
  }
}

///|
/// Whether a JSON-RPC error code lies in the reserved server-error band.
#proof_pure
pub fn is_jsonrpc_server_error(code : Int32) -> Bool {
  code <= -32000 && code >= -32099
}

///|
/// Advance a non-negative request identifier monotonically.
pub fn next_request_id(
  current : Int32,
) -> Int32 where {
  proof_require: current >= 0,
  proof_ensure: r => r > current,
} {
  current + 1
}

///|
/// Advance an EventStore sequence cursor strictly forward.
pub fn next_event_seq(
  current : Int64,
) -> Int64 where {
  proof_require: current >= 0L,
  proof_ensure: r => r > current,
} {
  current + 1L
}

///|
/// Whether `candidate` should be replayed after `last_seen`.
#proof_pure
pub fn should_replay_event(candidate : Int64, last_seen : Int64) -> Bool {
  candidate > last_seen
}

///|
/// Monotonicity law: replaying after `last_seen` never re-delivers `last_seen`.
pub fn replay_excludes_last_seen(
  last_seen : Int64,
) -> Bool where {
  proof_ensure: r => !r,
} {
  should_replay_event(last_seen, last_seen)
}

///|
/// Dual-era version classification: `1` for modern stateless, `0` for legacy
/// handshake, `-1` for unsupported revision codes.
#proof_pure
pub fn era_rank(code : Int32) -> Int32 {
  if code == 20260728 {
    1
  } else if code == 20251125 ||
    code == 20250618 ||
    code == 20250326 ||
    code == 20241105 {
    0
  } else {
    -1
  }
}

///|
/// Mutual exclusion law: a version cannot be both modern and legacy.
pub fn era_is_disjoint(code : Int32) -> Bool where { proof_ensure: r => r, } {
  let r = era_rank(code)
  !(r == 1 && r == 0)
}

///|
/// Monotonic OAuth scope level inclusion: `have` satisfies `need` iff
/// `need >= 0` and `have >= need`.
#proof_pure
pub fn scope_within(have : Int32, need : Int32) -> Bool {
  need >= 0 && have >= need
}

///|
/// Reflexivity of scope inclusion for non-negative scope levels.
pub fn scope_reflexive(
  level : Int32,
) -> Bool where {
  proof_require: level >= 0,
  proof_ensure: r => r,
} {
  level >= 0 && level >= level
}

///|
/// DPoP proof freshness window check: valid iff `|now - iat| <= max_age`.
#proof_pure
pub fn dpop_fresh(now : Int64, iat : Int64, max_age : Int64) -> Bool {
  if max_age < 0L {
    false
  } else {
    let diff = if now >= iat { now - iat } else { iat - now }
    diff <= max_age
  }
}

///|
/// Session idle expiry check: expired iff `timeout > 0` and idle duration
/// exceeds `timeout`.
#proof_pure
pub fn session_expired(
  now_ms : Int64,
  last_seen_ms : Int64,
  timeout_ms : Int64,
) -> Bool {
  timeout_ms > 0L && now_ms - last_seen_ms > timeout_ms
}

///|
/// Freshly created session at `now_ms` is never expired.
pub fn fresh_session_alive(
  now_ms : Int64,
  timeout_ms : Int64,
) -> Bool where {
  proof_require: timeout_ms >= 0L,
  proof_ensure: r => !r,
} {
  timeout_ms > 0L && now_ms - now_ms > timeout_ms
}

///|
/// Bounded ring-buffer drop count never goes negative.
pub fn ring_dropped(
  length : Int32,
  capacity : Int32,
) -> Int32 where {
  proof_require: capacity >= 1 && length >= 0,
  proof_ensure: r => r >= 0,
} {
  if length > capacity {
    length - capacity
  } else {
    0
  }
}

///|
/// Whether a decoded path segment length is safe (non-empty and within cap).
#proof_pure
pub fn valid_segment_len(len : Int32, max_len : Int32) -> Bool {
  len > 0 && len <= max_len
}

///|
/// Transitivity of OAuth scope inclusion: if `have >= mid >= need >= 0`, then
/// `have` satisfies `need`.
pub fn scope_transitive(
  have : Int32,
  mid : Int32,
  need : Int32,
) -> Bool where {
  proof_require: need >= 0 && mid >= need && have >= mid,
  proof_ensure: r => r,
} {
  need >= 0 && have >= need
}

///|
/// Idempotence law: clamping a pagination limit twice yields the same size.
pub fn clamp_page_limit_idempotent(
  limit : Int32,
) -> Bool where {
  proof_ensure: r => r,
} {
  let once = if limit < 1 { 1 } else if limit > 500 { 500 } else { limit }
  let twice = if once < 1 { 1 } else if once > 500 { 500 } else { once }
  twice == once
}

///|
/// Clamp a reported progress value into the valid `[0, total]` interval.
pub fn clamp_progress(
  progress : Int64,
  total : Int64,
) -> Int64 where {
  proof_require: total >= 0L,
  proof_ensure: r => r >= 0L && r <= total,
} {
  if progress < 0L {
    0L
  } else if progress > total {
    total
  } else {
    progress
  }
}

///|
/// Symmetry law: DPoP freshness depends only on the absolute clock skew.
pub fn dpop_fresh_symmetric(
  now : Int64,
  iat : Int64,
  max_age : Int64,
) -> Bool where {
  proof_ensure: r => r,
} {
  let a = if max_age < 0L {
    false
  } else {
    let diff = if now >= iat { now - iat } else { iat - now }
    diff <= max_age
  }
  let b = if max_age < 0L {
    false
  } else {
    let diff = if iat >= now { iat - now } else { now - iat }
    diff <= max_age
  }
  (a && b) || (!a && !b)
}

///|
/// Fail-closed law: a negative DPoP max-age window always rejects the proof.
pub fn dpop_rejects_negative_age(
  now : Int64,
  iat : Int64,
  max_age : Int64,
) -> Bool where {
  proof_require: max_age < 0L,
  proof_ensure: r => !r,
} {
  if max_age < 0L {
    false
  } else {
    let diff = if now >= iat { now - iat } else { iat - now }
    diff <= max_age
  }
}

///|
/// Capability negotiation intersection: a capability is active only when both
/// client and server advertise it.
#proof_pure
pub fn negotiated_cap(client_enabled : Bool, server_enabled : Bool) -> Bool {
  client_enabled && server_enabled
}

///|
/// Soundness law: neither peer can unilaterally enable a capability.
pub fn cap_intersection_sound(
  client_enabled : Bool,
  server_enabled : Bool,
) -> Bool where {
  proof_ensure: r => !r || (client_enabled && server_enabled),
} {
  negotiated_cap(client_enabled, server_enabled)
}
