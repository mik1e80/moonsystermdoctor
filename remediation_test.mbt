///|
test "diagnosed failures have actionable stable-code guidance" {
  let missing = @moonsystemdoctor.finding(Failed, "file_missing", "absent")
  assert_false(missing.remediation.is_empty())
  for
    code in [
      "tool_denied", "resource_permission", "dependency_snapshot_manifest", "resource_threshold",
    ] {
    assert_false(
      @moonsystemdoctor.finding(Error, code, "failed").remediation.is_empty(),
      msg=code,
    )
  }
  assert_eq(
    @moonsystemdoctor.finding(Passed, "resource_threshold", "ok").remediation,
    "",
  )
  assert_eq(
    @moonsystemdoctor.finding(Passed, "custom_ok", "ok").remediation,
    "",
  )
  assert_eq(
    @moonsystemdoctor.finding(
      Failed,
      "file_missing",
      "absent",
      remediation="Project-specific guidance",
    ).remediation,
    "Project-specific guidance",
  )
}
