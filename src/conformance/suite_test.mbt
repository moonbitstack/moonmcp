///|
async test "conformance suite passes all checks" {
  let results = @conformance.run_suite()
  assert_true(results.length() >= 5)
  for r in results {
    assert_true(r.passed)
  }
}
