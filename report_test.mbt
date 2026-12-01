///|
test "reports redact known secrets and credential evidence before serialization" {
  let result : @moonsystemdoctor.DiagnosticResult = {
    rule_id: "custom",
    category: "security",
    severity: High,
    duration_ms: 2L,
    finding: @moonsystemdoctor.finding(
      Failed,
      "example",
      "contains private-token <script>|",
      evidence=[
        { key: "API_KEY", value: "unknown-key", sensitive: false, },
        { key: "trace", value: "private-token", sensitive: false, },
      ],
      remediation="Do not print private-token",
    ),
  }
  for format in ["text", "json", "markdown"] {
    let metadata = @moonsystemdoctor.report_metadata(
      started_at_unix_ms=1234UL,
      os="test-os",
      backend="test-backend",
    )
    let text = @moonsystemdoctor.render_report(
      [result],
      format,
      secrets=["private-token"],
      metadata~,
    )
    assert_true(text.contains("test-os"))
    assert_true(text.contains("test-backend"))
    assert_true(text.contains("1234"))
    assert_false(text.contains("private-token"))
    assert_false(text.contains("unknown-key"))
    assert_true(text.contains("REDACTED"))
    if format == "json" {
      @json.parse(text) |> ignore
    }
    if format == "markdown" {
      assert_false(text.contains("<script>"))
    }
  }
  assert_true(
    try {
      @moonsystemdoctor.render_report([result], "json", max_bytes=8) |> ignore
      false
    } catch {
      _ => true
    },
  )
}
