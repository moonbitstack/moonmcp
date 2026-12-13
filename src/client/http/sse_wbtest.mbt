///|
test "step_sse_line decodes a data event via moonhttp/sse" {
  let parser = @sse.Parser::new()
  let saw_meta = Ref(false)
  assert_true(step_sse_line(parser, "id: evt-1\n", saw_meta) is None)
  assert_true(step_sse_line(parser, "retry: 1500\n", saw_meta) is None)
  assert_true(step_sse_line(parser, "data: {\"ok\":true}\n", saw_meta) is None)
  match step_sse_line(parser, "\n", saw_meta) {
    Some(frame) => {
      assert_eq(frame.data, Some("{\"ok\":true}"))
      assert_eq(frame.id, Some("evt-1"))
      assert_eq(frame.retry, Some(1500))
    }
    None => fail("expected SSE data frame")
  }
}

///|
test "step_sse_line emits priming event with id and retry when data is absent" {
  let parser = @sse.Parser::new()
  let saw_meta = Ref(false)
  assert_true(step_sse_line(parser, "id: prime-0\n", saw_meta) is None)
  assert_true(step_sse_line(parser, "retry: 2000\n", saw_meta) is None)
  match step_sse_line(parser, "\n", saw_meta) {
    Some(frame) => {
      assert_eq(frame.data, None)
      assert_eq(frame.id, Some("prime-0"))
      assert_eq(frame.retry, Some(2000))
    }
    None => fail("expected SSE priming frame")
  }
}
