///|
async test "scheduler isolates failures skips dependents and times out yielding work" {
  let registry = @moonsystemdoctor.Registry::new()
  registry.register(
    @moonsystemdoctor.rule(
      "slow",
      "test",
      _ => {
        @async.sleep(50)
        @moonsystemdoctor.finding(Passed, "ok", "ok")
      },
      timeout_ms=2,
    ),
  )
  registry.register(
    @moonsystemdoctor.rule("broken", "test", _ => {
      raise @moonsystemdoctor.DoctorError("private exception")
    }),
  )
  registry.register(
    @moonsystemdoctor.rule(
      "dependent",
      "test",
      _ => @moonsystemdoctor.finding(Passed, "ok", "ok"),
      dependencies=["broken"],
    ),
  )
  registry.register(
    @moonsystemdoctor.rule("independent", "test", _ => {
      @moonsystemdoctor.finding(Passed, "ok", "ok")
    }),
  )
  let results = registry.run(@moonsystemdoctor.context())
  assert_eq(
    results.map(r => r.rule_id).join(","),
    "slow,broken,dependent,independent",
  )
  assert_eq(
    results.map(r => r.finding.code).join(","),
    "timeout,execution_error,dependency_blocked,ok",
  )
}

///|
test "scheduler rejects cycles and unknown prerequisites before execution" {
  let registry = @moonsystemdoctor.Registry::new()
  registry.register(
    @moonsystemdoctor.rule(
      "a",
      "test",
      _ => @moonsystemdoctor.finding(Passed, "ok", "ok"),
      dependencies=["b"],
    ),
  )
  assert_true(
    try {
      registry.plan() |> ignore
      false
    } catch {
      _ => true
    },
  )
  registry.register(
    @moonsystemdoctor.rule(
      "b",
      "test",
      _ => @moonsystemdoctor.finding(Passed, "ok", "ok"),
      dependencies=["a"],
    ),
  )
  assert_true(
    try {
      registry.plan() |> ignore
      false
    } catch {
      _ => true
    },
  )
}

///|
async test "selection includes prerequisites and cancellation avoids execution" {
  let registry = @moonsystemdoctor.Registry::new()
  registry.register(
    @moonsystemdoctor.rule("a", "test", _ => {
      @moonsystemdoctor.finding(Passed, "ok", "ok")
    }),
  )
  registry.register(
    @moonsystemdoctor.rule(
      "b",
      "test",
      _ => @moonsystemdoctor.finding(Passed, "ok", "ok"),
      dependencies=["a"],
    ),
  )
  assert_eq(registry.plan(selected=["b"]).length(), 2)
  let token = @moonsystemdoctor.Cancellation::new()
  token.cancel()
  let results = registry.run(@moonsystemdoctor.context(), cancellation=token)
  assert_eq(results[0].finding.code, "cancelled")
}
