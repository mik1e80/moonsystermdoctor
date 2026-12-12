///|
async test "environment values stay out of findings and PATH compares full entries" {
  let registry = @moonsystemdoctor.Registry::new()
  registry.register(@moonsystemdoctor.environment_rule("secret", "TOKEN"))
  let result = registry.run(
    @moonsystemdoctor.context(facts={ "TOKEN": "private-token" }),
  )
  assert_eq(result[0].finding.evidence.length(), 0)
  assert_eq(result[0].finding.code, "env_present")
  assert_eq(
    @moonsystemdoctor.inspect_path("/usr/bin-extra", "/usr/bin").code,
    "path_missing",
  )
  assert_eq(
    @moonsystemdoctor.inspect_path("/usr/bin::/bin", "/bin").code,
    "path_empty_entry",
  )
  assert_eq(
    @moonsystemdoctor.inspect_path(
      "C:\\Tools;C:\\Windows",
      "c:\\tools",
      windows=true,
    ).code,
    "path_present",
  )
  let missing = registry.run(@moonsystemdoctor.context())
  assert_eq(missing[0].finding.code, "env_missing")
}

///|
test "a missing directory is a failure even with empty PATH entries" {
  for
    (path, wanted, windows) in [
      ("", "/bin", false),
      ("/usr/local/bin::/opt", "/bin", false),
      ("C:\\Tools;;C:\\Windows", "D:\\missing", true),
    ] {
    let result = @moonsystemdoctor.inspect_path(path, wanted, windows~)
    assert_eq(result.status.label(), "failed")
    assert_eq(result.code, "path_missing")
  }
  assert_eq(
    @moonsystemdoctor.inspect_path(
      "C:\\Tools;;C:\\Windows",
      "c:/tools",
      windows=true,
    ).code,
    "path_empty_entry",
  )
}

///|
async test "Windows variable queries and conditions follow the same case rules" {
  for os in ["windows", "linux"] {
    let facts = { "doctor.os": os, "MSD_EXAMPLE": "ok" }
    let result = (@moonsystemdoctor.environment_rule(
      "check",
      "msd_example",
      expected="ok",
    ).execute)(@moonsystemdoctor.context(facts~))
    assert_eq(
      result.code,
      if os == "windows" {
        "env_present"
      } else {
        "env_missing"
      },
    )
    let condition : @moonsystemdoctor.Condition = All([
      Present("msd_example"),
      Equals("Msd_Example", "ok"),
    ])
    assert_eq(condition.evaluate(facts), os == "windows")
  }
}
