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
      secrets=["private", "private-token"],
      metadata~,
    )
    assert_true(text.contains("test-os"))
    assert_true(text.contains("test-backend"))
    assert_true(text.contains("1234"))
    assert_false(text.contains("private-token"))
    assert_false(text.contains("REDACTED]-token"))
    assert_false(text.contains("unknown-key"))
    assert_true(text.contains("REDACTED"))
    if format == "json" {
      @json.parse(text) |> ignore
      assert_true(text.contains("\"completed\": true"))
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

///|
test "sensitive evidence values are hidden when repeated within the same finding" {
  let result : @moonsystemdoctor.DiagnosticResult = {
    rule_id: "custom",
    category: "example",
    severity: Medium,
    duration_ms: 1L,
    finding: @moonsystemdoctor.finding(
      Failed,
      "example",
      "trace=sunrise42",
      remediation="Replace sunset43",
      evidence=[
        { key: "trace", value: "sunrise42", sensitive: true, },
        { key: "X-API-Key", value: "sunset43", sensitive: false, },
        { key: "note", value: "sunrise42 and sunset43", sensitive: false, },
        { key: "mode", value: "public", sensitive: false, },
      ],
    ),
  }
  for format in ["json", "markdown", "text"] {
    let report = @moonsystemdoctor.render_report([result], format)
    assert_false(report.contains("sunrise42"))
    assert_false(report.contains("sunset43"))
    assert_true(report.contains("public"))
    assert_true(report.contains("REDACTED"))
  }
}

///|
test "report limits count UTF-8 bytes and indicate incomplete runs" {
  let result : @moonsystemdoctor.DiagnosticResult = {
    rule_id: "time",
    category: "project",
    severity: High,
    duration_ms: 0L,
    finding: @moonsystemdoctor.finding(
      Skipped,
      "budget_exhausted",
      "测试🌙",
    ),
  }
  let report = @moonsystemdoctor.render_report([result], "text")
  assert_true(report.contains("测试🌙"))
  assert_true(
    report.contains("completed=false termination_reason=budget_exhausted"),
  )
  assert_false(@moonsystemdoctor.run_completed([result]))
  assert_false(@moonsystemdoctor.run_completed([]))
  let longer = try {
    @moonsystemdoctor.render_report([result], "text", max_bytes=report.length())
    |> ignore
    false
  } catch {
    _ => true
  }
  assert_true(longer)
}

///|
test "coverage reports incomplete diagnoses with consistent counts and precedence" {
  fn result(
    status : @moonsystemdoctor.Status,
    code : String,
  ) -> @moonsystemdoctor.DiagnosticResult {
    {
      rule_id: code,
      category: "checks",
      severity: Medium,
      duration_ms: 0L,
      finding: @moonsystemdoctor.finding(status, code, "diagnosis"),
    }
  }
  let passed = result(Passed, "cancelled")
  let failed = result(Failed, "failed")
  let exception = result(Error, "execution_error")
  let timeout = result(Error, "timeout")
  let budget = result(Skipped, "budget_exhausted")
  let cancelled = result(Skipped, "cancelled")
  let unsupported = result(Unsupported, "unsupported")
  assert_true(@moonsystemdoctor.run_completed([passed, failed]))
  for
    (results, reason, done, incomplete, interrupted) in [
      ([], "no_checks", 0.0, 0.0, 0.0),
      ([passed, failed], "completed", 2.0, 0.0, 0.0),
      ([passed, failed, unsupported], "checks_not_executed", 2.0, 1.0, 0.0),
      ([failed, exception], "execution_error", 1.0, 1.0, 0.0),
      ([failed, exception, timeout], "rule_timeout", 1.0, 2.0, 1.0),
      ([failed, timeout, budget], "budget_exhausted", 1.0, 2.0, 2.0),
      ([failed, timeout, budget, cancelled], "cancelled", 1.0, 3.0, 3.0),
    ] {
    let report = @moonsystemdoctor.render_report(results, "json")
    guard @json.parse(report) is Object(fields) &&
      fields.get("termination_reason") is Some(String(actual_reason)) &&
      fields.get("summary") is Some(Object(summary)) &&
      summary.get("completed_checks") is Some(Number(actual_done, ..)) &&
      summary.get("incomplete_checks") is Some(Number(actual_incomplete, ..)) &&
      summary.get("interrupted_checks") is Some(Number(actual_interrupted, ..)) else {
      fail("report did not expose coverage fields")
    }
    assert_eq(actual_reason, reason)
    assert_eq(actual_done, done)
    assert_eq(actual_incomplete, incomplete)
    assert_eq(actual_interrupted, interrupted)
    assert_eq(@moonsystemdoctor.run_completed(results), reason == "completed")
  }
}

///|
test "report bounds and identifiers survive secret collisions and excess evidence" {
  let evidence : Array[@moonsystemdoctor.Evidence] = Array::make(32, {
    key: "test",
    value: "ok",
    sensitive: false,
  })
  evidence.push({ key: "passwd", value: "sample_hidden", sensitive: false, })
  let r : @moonsystemdoctor.DiagnosticResult = {
    rule_id: "test.host",
    category: "host",
    severity: High,
    duration_ms: -5L,
    finding: @moonsystemdoctor.finding(
      Failed,
      "host_failure",
      "sample_hidden",
      evidence~,
    ),
  }
  let output = @moonsystemdoctor.render_report([r], "json", secrets=["host"])
  assert_false(output.contains("sample_hidden"))
  assert_true(output.contains("host_failure"))
  assert_true(output.contains("test.host"))
  assert_true(output.contains("\"duration_ms\": 0"))
  assert_eq(@moonsystemdoctor.display_text("abcd", limit=2), "ab")
  assert_eq(@moonsystemdoctor.display_text("abcd", limit=0), "")
}

///|
test "report rejects excess evidence without losing late secrets" {
  let entries : Array[@moonsystemdoctor.Evidence] = Array::make(255, {
    key: "public",
    value: "copied-secret",
    sensitive: false,
  })
  entries.push({ key: "pwd", value: "copied-secret", sensitive: false, })
  fn result() -> @moonsystemdoctor.DiagnosticResult {
    {
      rule_id: "check",
      category: "host",
      severity: High,
      duration_ms: 1L,
      finding: @moonsystemdoctor.finding(
        Failed,
        "sample",
        "copied-secret",
        evidence=entries,
      ),
    }
  }
  for format in ["json", "markdown", "text"] {
    let report = @moonsystemdoctor.render_report([result()], format)
    assert_false(report.contains("copied-secret"))
    if format == "json" {
      guard @json.parse(report) is Object(fields) &&
        fields.get("results") is Some(Array([Object(row)])) &&
        row.get("evidence") is Some(Array(items)) else {
        fail("missing evidence")
      }
      assert_eq(items.length(), 32)
    }
  }
  entries.push({ key: "token", value: "too-many", sensitive: true, })
  for format in ["json", "markdown", "text"] {
    let error = try {
      ignore(@moonsystemdoctor.render_report([result()], format))
      None
    } catch {
      @moonsystemdoctor.DoctorError(message) => Some(message)
    }
    assert_eq(error, Some("report evidence exceeds 256 entries per finding"))
  }
}
