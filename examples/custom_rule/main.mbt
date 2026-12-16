///|
/// Third-party callers can register an async callback without modifying the engine.
async fn main {
  let registry = @doctor.Registry::new()
  registry.register(
    @doctor.rule(
      "project.mode",
      "project",
      ctx => {
        if ctx.facts.get("PROJECT_MODE") == Some("ci") {
          @doctor.finding(Passed, "mode_valid", "Project is configured for CI")
        } else {
          @doctor.finding(
            Warning,
            "mode_unset",
            "Project mode is not CI",
            remediation="Set PROJECT_MODE=ci for CI jobs",
          )
        }
      },
      name="Project mode",
      severity=Low,
    ),
  )
  let results = @async.with_timeout(5000, () => {
    registry.run(@doctor.context(facts={ "PROJECT_MODE": "ci" }))
  })
  println(@doctor.render_report(results, "markdown"))
}
