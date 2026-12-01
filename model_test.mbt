///|
test "six statuses remain distinct in aggregation" {
  let states : Array[@moonsystemdoctor.Status] = [
    Passed,
    Warning,
    Failed,
    Skipped,
    Unsupported,
    Error,
  ]
  let results = states.map(s => @moonsystemdoctor.DiagnosticResult::{
    rule_id: s.label(),
    category: "test",
    severity: Info,
    finding: @moonsystemdoctor.finding(s, "test", "test"),
    duration_ms: 0L,
  })
  let summary = @moonsystemdoctor.summarize(results)
  assert_eq(summary.passed, 1)
  assert_eq(summary.unsupported, 1)
  assert_eq(summary.errors, 1)
  assert_eq(summary.exit_code(), 2)
  assert_eq(@moonsystemdoctor.summarize([]).exit_code(), 0)
}
