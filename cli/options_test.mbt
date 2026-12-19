///|
test "CLI parses selections and rejects ambiguous input" {
  let options = @cli.parse([
    "check", "--profile", "ci", "--format", "json", "--strict", "--require-complete",
  ])
  assert_eq(options.format, "json")
  assert_true(options.strict)
  assert_true(options.require_complete)
  for
    args in [
      ["check", "--format", "json", "--format", "text"],
      ["check", "--config", "../secret"],
      ["check", "--budget-ms", "0"],
      ["check", "--jobs", "0x2"],
      ["check", "--budget-ms", "1_0"],
      ["check", "--jobs", "+2"],
      ["rules"],
      ["version", "--root", "."],
      ["check", "--unknown"],
    ] {
    assert_true(
      try {
        @cli.parse(args) |> ignore
        false
      } catch {
        _ => true
      },
    )
  }
}
