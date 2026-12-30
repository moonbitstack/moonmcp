///|
test "moonmcp formal laws" {
  assert_eq(@laws.clamp_page_limit(0), 1)
  assert_eq(@laws.clamp_page_limit(999), 500)
  assert_eq(@laws.clamp_page_limit(50), 50)
  assert_true(@laws.is_jsonrpc_server_error(-32001))
  assert_false(@laws.is_jsonrpc_server_error(-32600))
  assert_eq(@laws.next_request_id(7), 8)
  assert_true(@laws.scope_transitive(3, 2, 1))
  assert_true(@laws.clamp_page_limit_idempotent(0))
  assert_true(@laws.clamp_page_limit_idempotent(999))
  assert_eq(@laws.clamp_progress(-5L, 100L), 0L)
  assert_eq(@laws.clamp_progress(150L, 100L), 100L)
  assert_eq(@laws.clamp_progress(42L, 100L), 42L)
  assert_true(@laws.dpop_fresh_symmetric(100L, 95L, 10L))
  assert_false(@laws.dpop_rejects_negative_age(100L, 100L, -1L))
  assert_true(@laws.cap_intersection_sound(true, true))
  assert_false(@laws.cap_intersection_sound(true, false))
}
