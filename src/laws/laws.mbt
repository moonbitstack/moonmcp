///|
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
#proof_pure
pub fn is_jsonrpc_server_error(code : Int32) -> Bool {
  code <= -32000 && code >= -32099
}

///|
pub fn next_request_id(
  current : Int32,
) -> Int32 where {
  proof_require: current >= 0,
  proof_ensure: r => r > current,
} {
  current + 1
}
