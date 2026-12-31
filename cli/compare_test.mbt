///|
test "report comparison ignores messages and detects additions removals and changed codes" {
  let old =
    #|{"schema_version":1,"results":[{"rule_id":"x","status":"failed","code":"missing","message":"private"}]}
  let new_report = old.replace(old="missing", new="denied")
  assert_eq(
    @cli.compare_reports(old, old.replace(old="private", new="ok")),
    "[]",
  )
  let change = @cli.compare_reports(old, new_report)
  assert_true(change.contains("denied") && change.contains("missing"))
  assert_false(change.contains("private"))
  let added = @cli.compare_reports(old, old.replace(old="x", new="y"))
  assert_true(
    added.contains("\"before\":null") && added.contains("\"after\":null"),
  )
  assert_true(
    (Some(@cli.compare_reports(old, "{}")) catch { _ => None }) is None,
  )
  assert_true(
    (Some(@cli.parse(["compare", "--before", "../x", "--after", "y"])) catch {
      _ => None
    })
    is None,
  )
}
