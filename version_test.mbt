///|
test "SemVer precedence and bounded conjunctive constraints" {
  let ordered = [
    "1.0.0-alpha", "1.0.0-alpha.1", "1.0.0-alpha.beta", "1.0.0-beta", "1.0.0-beta.2",
    "1.0.0-beta.11", "1.0.0-rc.1", "1.0.0",
  ]
  for i in 1..<ordered.length() {
    assert_true(
      @moonsystemdoctor.Version::parse(ordered[i - 1]).compare(
        @moonsystemdoctor.Version::parse(ordered[i]),
      ) <
      0,
    )
  }
  assert_eq(
    @moonsystemdoctor.Version::parse("1.0.0+build.2").compare(
      @moonsystemdoctor.Version::parse("1.0.0"),
    ),
    0,
  )
  let req = @moonsystemdoctor.Requirement::parse("^0.2.3 >=0.2.5")
  assert_true(req.accepts(@moonsystemdoctor.Version::parse("0.2.9")))
  assert_false(req.accepts(@moonsystemdoctor.Version::parse("0.3.0")))
  assert_false(req.accepts(@moonsystemdoctor.Version::parse("0.2.6-beta")))
  assert_true(
    @moonsystemdoctor.Requirement::parse(">=2.0.0 <1.0.0").conflicts(),
  )
  for invalid in ["01.0.0", "1.0", "1.0.0-01", "1.0.0+"] {
    assert_true(
      try {
        @moonsystemdoctor.Version::parse(invalid) |> ignore
        false
      } catch {
        _ => true
      },
    )
  }
}

///|
test "comma-delimited constraints evaluate every bound" {
  let req = @moonsystemdoctor.Requirement::parse(">=1.0.0,>=1.2.0,<2.0.0")
  assert_false(req.accepts(@moonsystemdoctor.Version::parse("1.1.0")))
  assert_true(req.accepts(@moonsystemdoctor.Version::parse("1.3.0")))
  assert_false(req.accepts(@moonsystemdoctor.Version::parse("2.0.0")))
}

///|
async test "dependency distinguishes missing mismatch conflict and malformed inventory" {
  let registry = @moonsystemdoctor.Registry::new()
  registry.register(
    @moonsystemdoctor.dependency_rule("dep", "example/lib", ">=1.0.0 <2.0.0"),
  )
  let missing = registry.run(@moonsystemdoctor.context())
  assert_eq(missing[0].finding.code, "dependency_missing")
  let bad = registry.run(
    @moonsystemdoctor.context(facts={
      "dependency.example/lib": "not-a-version",
    }),
  )
  assert_eq(bad[0].finding.code, "dependency_invalid_version")
  let mismatch = registry.run(
    @moonsystemdoctor.context(facts={ "dependency.example/lib": "2.0.0" }),
  )
  assert_eq(mismatch[0].finding.code, "dependency_mismatch")
}

///|
test "requirements detect gaps between releases and prereleases" {
  for
    requirement in [
      ">1.0.0 <1.0.1", "<0.0.0", ">1.0.0-alpha <1.0.0-alpha.0", ">2147483647.2147483647.2147483647",
    ] {
    assert_true(@moonsystemdoctor.Requirement::parse(requirement).conflicts())
  }
  for
    requirement in [
      ">1.0.0 <1.0.2", ">1.0.0 <1.0.1-alpha", ">1.0.0-alpha <=1.0.0-alpha.0", ">1.0.2147483647 <=1.1.0",
    ] {
    assert_false(@moonsystemdoctor.Requirement::parse(requirement).conflicts())
  }
}

///|
test "caret and tilde ranges handle the maximum component without overflow" {
  for
    (constraint, accepted, rejected) in [
      ("~1.2147483647.4", "1.2147483647.5", "2.0.0"),
      ("^0.2147483647.4", "0.2147483647.5", "1.0.0"),
      ("^0.0.2147483647", "0.0.2147483647", "0.1.0"),
      ("^2147483647.0.0", "2147483647.2147483647.2147483647", "2147483646.9.0"),
      ("^2147483647.0.0 <2147483647.2.0", "2147483647.1.0", "2147483647.2.0"),
    ] {
    let requirement = @moonsystemdoctor.Requirement::parse(constraint)
    assert_false(requirement.conflicts())
    assert_true(requirement.accepts(@moonsystemdoctor.Version::parse(accepted)))
    assert_false(
      requirement.accepts(@moonsystemdoctor.Version::parse(rejected)),
    )
  }
}

///|
async test "conflicts, mismatches and explicit prereleases have distinct outcomes" {
  for
    (constraint, version, expected) in [
      (">1.0.0 <1.0.1", "1.0.0", "dependency_conflict"),
      ("<0.0.0", "0.0.0", "dependency_conflict"),
      (">1.0.0 <1.0.1-rc.2", "1.0.1-rc.1", "dependency_satisfied"),
      ("^1.0.0", "2.0.0", "dependency_mismatch"),
    ] {
    let rule = @moonsystemdoctor.dependency_rule("dep", "lib", constraint)
    let result = (rule.execute)(
      @moonsystemdoctor.context(facts={ "dependency.lib": version }),
    )
    assert_eq(result.code, expected)
  }
  for constraint in ["*", ">=0.10.7", ">=1.0.0-rc1"] {
    assert_eq(
      @moonsystemdoctor.Requirement::parse(constraint).accepts(
        @moonsystemdoctor.Version::parse("1.0.0-rc1+3c0520448"),
      ),
      constraint == ">=1.0.0-rc1",
    )
  }
}
