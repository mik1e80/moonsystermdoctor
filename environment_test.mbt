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
