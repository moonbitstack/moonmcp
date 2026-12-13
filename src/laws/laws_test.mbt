///|
test "moonmcp formal laws" {
  assert_eq(@laws.clamp_page_limit(0), 1)
  assert_eq(@laws.clamp_page_limit(999), 500)
  assert_eq(@laws.clamp_page_limit(50), 50)
  assert_true(@laws.is_jsonrpc_server_error(-32001))
  assert_false(@laws.is_jsonrpc_server_error(-32600))
  assert_eq(@laws.next_request_id(7), 8)
}
