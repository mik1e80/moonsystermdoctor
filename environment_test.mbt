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

///|
async test "missing PATH blocks callbacks while warnings still release them" {
  for
    path in [
      ":/bin", "/bin::/opt", "/bin:", "", "/bin", "/target:", "/target:/target",
    ] {
    let missing = !path.contains("/target")
    for jobs in [1, 4, 32] {
      let registry = @moonsystemdoctor.Registry::new()
      let mut calls = 0
      registry.register(@moonsystemdoctor.path_rule("path", "/target"))
      registry.register(
        @moonsystemdoctor.rule(
          "next",
          "demo",
          _ => {
            calls += 1
            @moonsystemdoctor.finding(Passed, "ran", "ran")
          },
          dependencies=["path"],
        ),
      )
      let results = registry.run(
        @moonsystemdoctor.context(facts={ "PATH": path }),
        jobs~,
      )
      let first = results[0].finding
      assert_eq(
        first.status.label(),
        if missing {
          "failed"
        } else {
          "warning"
        },
      )
      if missing {
        assert_eq(first.code, "path_missing")
        if path != "/bin" {
          assert_eq(first.evidence[0].value, "path_empty_entry")
        }
      }
      assert_eq(calls, if missing { 0 } else { 1 })
      assert_eq(
        results[1].finding.code,
        if missing {
          "dependency_blocked"
        } else {
          "ran"
        },
      )
      let summary = @moonsystemdoctor.summarize(results)
      assert_eq(summary.exit_code(), if missing { 1 } else { 0 })
      assert_eq(summary.exit_code(strict=true), 1)
    }
  }
}

///|
test "POSIX whitespace is a real path component" {
  assert_eq(
    @moonsystemdoctor.inspect_path("/bin: ", "/bin").code,
    "path_present",
  )
  assert_eq(@moonsystemdoctor.inspect_path("/bin: ", " ").code, "path_present")
}
