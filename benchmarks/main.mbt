///|
async fn main {
  println(
    "rules,register_ms,plan_ms,serial_ms,jobs8_ms,json_redaction_ms,json_chars",
  )
  for n in [100, 500, 1000, 4096] {
    let start = @async.now()
    let registry = @doctor.Registry::new(max_rules=n)
    for i in 0..<n {
      // Eight independent chains allow real overlap between ready checks.
      let dependencies = if i < 8 { [] } else { ["rule.\{i-8}"] }
      registry.register(
        @doctor.rule(
          "rule.\{i}",
          "bench",
          _ => {
            if i % 16 < 8 {
              @async.sleep(1)
            }
            @doctor.finding(Passed, "ok", "bench-secret", evidence=[
              { key: "token", value: "bench-secret", sensitive: true, },
            ])
          },
          dependencies~,
        ),
      )
    }
    let registered = @async.now()
    assert_eq(registry.plan().length(), n)
    let planned = @async.now()
    let serial = registry.run(@doctor.context(), jobs=1)
    let sequential = @async.now()
    let parallel = registry.run(@doctor.context(), jobs=8)
    let concurrent = @async.now()
    assert_eq(@doctor.summarize(serial).passed, n)
    assert_eq(@doctor.summarize(parallel).passed, n)
    let encoded = @doctor.render_report(parallel, "json")
    assert_false(encoded.contains("bench-secret"))
    println(
      "\{n},\{registered-start},\{planned-registered},\{sequential-planned},\{concurrent-sequential},\{@async.now()-concurrent},\{encoded.length()}",
    )
  }
  let rules : Array[Json] = Array::makei(256, i => {
    "id": "host.\{i}",
    "type": "platform",
  })
  let source : Json = { "schema_version": 1, "rules": Json::array(rules) }
  let input = source.stringify()
  let mock = @doctor.MockPlatform::new()
  let start = @async.now()
  for _ in 0..<100 {
    ignore(@doctor.Configuration::parse(input, mock))
  }
  println("config_256_rules_100_parses_ms=\{@async.now()-start}")
}
