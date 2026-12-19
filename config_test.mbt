///|
async test "declarative config profiles include prerequisites and inventory feeds dependency rules" {
  let mock : &@moonsystemdoctor.Platform = @moonsystemdoctor.MockPlatform::new(facts={
    "HOME": "/home/user",
  })
  let source =
    #|{"schema_version":1,"inventory":{"example/lib":"1.2.3"},"rules":[
    #|{"id":"env","type":"environment","key":"HOME"},
    #|{"id":"dep","type":"dependency","package":"example/lib","constraint":"^1.0.0","dependencies":["env"],"when":{"present":"HOME"}}
    #|],"profiles":{"ci":["dep"]}}
  let config = @moonsystemdoctor.Configuration::parse(source, mock)
  let selected = config.selection(profile="ci")
  let results = config.registry.run(config.context(mock), selected~)
  assert_eq(results.length(), 2)
  assert_eq(@moonsystemdoctor.summarize(results).passed, 2)
  assert_true(
    try {
      config.selection(category="unknown") |> ignore
      false
    } catch {
      _ => true
    },
  )
}

///|
test "category selection validates stale profiles and includes transitive prerequisites" {
  let source =
    #|{"schema_version":1,"rules":[
    #|{"id":"base","type":"platform"},
    #|{"id":"mid","type":"filesystem","path":"moon.mod","dependencies":["base"]},
    #|{"id":"top","type":"tool","tool":"moon","dependencies":["mid"]},
    #|{"id":"other","type":"tool","tool":"git"}
    #|],"profiles":{"ci":["top"]}}
  let config = @moonsystemdoctor.Configuration::parse(
    source,
    @moonsystemdoctor.MockPlatform::new(),
  )
  let selected = config.selection(profile="ci", category="toolchain")
  assert_eq(config.registry.plan(selected~).map(r => r.id), [
    "base", "mid", "top",
  ])
  config.registry.set_enabled("top", false)
  assert_true(
    (Some(config.selection(profile="ci")) catch { _ => None }) is None,
  )
  config.registry.unregister("top")
  assert_true(
    (Some(config.selection(profile="ci", category="toolchain")) catch {
      _ => None
    })
    is None,
  )
}

///|
test "declarative config denies commands malformed fields cycles and unsafe paths" {
  let mock : &@moonsystemdoctor.Platform = @moonsystemdoctor.MockPlatform::new()
  for
    source in [
      "{\"schema_version\":1,\"rules\":[],\"command\":\"whoami\"}", "{\"schema_version\":1,\"rules\":[{\"id\":\"x\",\"type\":\"filesystem\",\"path\":\"../secret\"}]}",
      "{\"schema_version\":1,\"rules\":[{\"id\":\"x\",\"type\":\"environment\",\"key\":\"HOME\",\"dependencies\":[\"x\"]}]}",
    ] {
    assert_true(
      try {
        @moonsystemdoctor.Configuration::parse(source, mock) |> ignore
        false
      } catch {
        _ => true
      },
    )
  }
}

///|
test "TCP configuration requires an integer port in range" {
  let mock : &@moonsystemdoctor.Platform = @moonsystemdoctor.MockPlatform::new()
  let prefix = "{\"schema_version\":1,\"rules\":[{\"id\":\"tcp\",\"type\":\"tcp\",\"host\":\"localhost\""
  for
    field in [
      "", ",\"port\":0", ",\"port\":65536", ",\"port\":1.5", ",\"port\":\"80\"",
    ] {
    assert_true(
      try {
        @moonsystemdoctor.Configuration::parse(prefix + field + "}]}", mock)
        |> ignore
        false
      } catch {
        _ => true
      },
    )
  }
  for port in [1, 65535] {
    let config = @moonsystemdoctor.Configuration::parse(
      prefix + ",\"port\":" + port.to_string() + "}]}",
      mock,
    )
    assert_eq(config.selection(), ["tcp"])
  }
}

///|
async test "unknown resource names are invalid but missing capabilities are unsupported" {
  let mock = @moonsystemdoctor.MockPlatform::new()
  let input =
    #|{"schema_version":1,"rules":[{"id":"cpu","type":"resource","metric":"cpu_counts","minimum":1}]}
  assert_true(
    try {
      @moonsystemdoctor.Configuration::parse(input, mock) |> ignore
      false
    } catch {
      _ => true
    },
  )
  let config = @moonsystemdoctor.Configuration::parse(
    input.replace(old="cpu_counts", new="cpu_count"),
    mock,
  )
  assert_eq(
    config.registry.run(config.context(mock))[0].finding.status.label(),
    "unsupported",
  )
}

///|
async test "Windows reserved aliases do not satisfy conditions and profile selections are unique" {
  let host = @moonsystemdoctor.MockPlatform::new(facts={
    "doctor.os": "windows",
    "DEPENDENCY.FOO": "1.0.0",
    "Dependency_Source.foo": "registry",
  })
  let source =
    #|{"schema_version":1,"rules":[{"id":"os","type":"platform","when":{"present":"dependency.foo"}},{"id":"bar","name":"","type":"platform","when":{"present":"dependency_source.foo"}}],"profiles":{"ci":["os","bar","os"]}}
  let config = @moonsystemdoctor.Configuration::parse(source, host)
  assert_eq(config.registry.list().map(r => r.name), ["os", "bar"])
  assert_eq(config.selection(profile="ci"), ["os", "bar"])
  let results = config.registry.run(config.context(host))
  assert_eq(results.map(r => r.finding.code), [
    "condition_false", "condition_false",
  ])
  assert_true(results.iter().all(r => !r.finding.remediation.is_empty()))
}
