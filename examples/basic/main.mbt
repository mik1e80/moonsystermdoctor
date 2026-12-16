///|
async fn main {
  let platform : &@doctor.Platform = @doctor.MockPlatform::new(
    facts={
      "doctor.os": "mock",
      "doctor.arch": "simulated",
      "PROJECT_MODE": "ci",
    },
    observations={
      "file:read:moon.mod": @doctor.finding(
        Passed,
        "file_accessible",
        "Mock module file is readable",
      ),
    },
  )
  let registry = @doctor.Registry::new()
  registry.register(@doctor.platform_rule())
  registry.register(
    @doctor.environment_rule("environment.mode", "PROJECT_MODE", expected="ci"),
  )
  registry.register(
    @doctor.platform_check(
      "filesystem.module",
      "filesystem",
      platform,
      File("moon.mod", Read),
    ),
  )
  let result = @async.with_timeout(5000, () => {
    registry.run(@doctor.context(facts=platform.facts()))
  })
  println(@doctor.render_report(result, "text"))
}
