///|
test "diagnosed failures have actionable stable-code guidance" {
  let missing = @moonsystemdoctor.finding(Failed, "file_missing", "absent")
  assert_false(missing.remediation.is_empty())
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
