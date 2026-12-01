///|
async test "ready rules overlap and cancellation stops active work" {
  let registry = @moonsystemdoctor.Registry::new()
  let cancel = @moonsystemdoctor.Cancellation::new()
  let mut started = 0
  for id in ["first", "second"] {
    registry.register(
      @moonsystemdoctor.rule(id, "demo", _ => {
        started += 1
        if started == 2 {
          cancel.cancel()
        }
        @async.sleep(100)
        @moonsystemdoctor.finding(Passed, "completed", "Completed")
      }),
    )
  }
  let results = registry.run(
    @moonsystemdoctor.context(),
    jobs=2,
    cancellation=cancel,
  )
  assert_eq(started, 2)
  assert_eq(results.map(r => r.finding.code), ["cancelled", "cancelled"])
  assert_eq(results.map(r => r.rule_id), registry.plan().map(r => r.id))
}
