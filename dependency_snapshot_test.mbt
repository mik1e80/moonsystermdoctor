///|
test "direct Moon imports retain observed version and source" {
  let content = "{\"version\":1,\"status\":\"success\",\"root\":0,\"modules\":[{}, {\"name\":\"demo/lib\",\"version\":\"1.2.3\",\"source\":{\"kind\":\"registry\"}}],\"edges\":[{\"from\":0,\"to\":1,\"name\":\"demo/lib\"}]}"
  assert_eq(
    @moonsystemdoctor.read_moon_dependency(content, "demo/lib"),
    Some(("1.2.3", "registry")),
  )
  assert_eq(
    @moonsystemdoctor.read_moon_dependency(content, "demo/absent"),
    None,
  )
  let missing_source = content.replace(old="registry", new="")
  let rejected = try {
    @moonsystemdoctor.read_moon_dependency(missing_source, "demo/lib") |> ignore
    false
  } catch {
    _ => true
  }
  assert_true(rejected)
}

///|
async test "explicit inventory checks source and version without relying on host variables" {
  let mock : &@moonsystemdoctor.Platform = @moonsystemdoctor.MockPlatform::new(facts={
    "dependency.demo/lib": "1.2.3",
    "dependency_source.demo/lib": "registry",
  })
  let source =
    #|{"schema_version":1,"inventory":{},"rules":[{"id":"dep","type":"dependency","package":"demo/lib","constraint":"^1.0.0","source":"registry"}]}
  for
    (inventory, expected) in [
      ("{}", "dependency_missing"),
      ("{\"demo/lib\":\"1.2.3\"}", "dependency_source_missing"),
      (
        "{\"demo/lib\":{\"version\":\"1.2.3\",\"source\":\"local\"}}", "dependency_source",
      ),
      (
        "{\"demo/lib\":{\"version\":\"2.0.0\",\"source\":\"registry\"}}", "dependency_mismatch",
      ),
      (
        "{\"demo/lib\":{\"version\":\"1.2.3\",\"source\":\"registry\"}}", "dependency_satisfied",
      ),
    ] {
    let config = @moonsystemdoctor.Configuration::parse(
      source.replace(old="{}", new=inventory),
      mock,
    )
    let results = config.registry.run(config.context(mock))
    assert_eq(results[0].finding.code, expected)
    assert_eq(
      @moonsystemdoctor.summarize(results).exit_code(),
      if expected == "dependency_satisfied" {
        0
      } else {
        1
      },
    )
  }
  let without_source = @moonsystemdoctor.Configuration::parse(
    source.replace(old=",\"source\":\"registry\"", new=""),
    mock,
  )
  let missing = without_source.registry.run(without_source.context(mock))
  assert_eq(missing[0].finding.code, "dependency_missing")
}

///|
test "inventory objects require a valid version and nonblank source" {
  let source =
    #|{"schema_version":1,"inventory":{"lib":{}},"rules":[{"id":"dep","type":"dependency","package":"lib","constraint":"*"}]}
  for
    invalid in [
      "{\"version\":\"1.0.0\"}", "{\"version\":\"1.0.0\",\"source\":\" \"}", "{\"version\":\"bad\",\"source\":\"local\"}",
      "{\"version\":\"1.0.0\",\"source\":\"registry\",\"other\":true}",
    ] {
    assert_true(
      try {
        @moonsystemdoctor.Configuration::parse(
          source.replace(old="{}", new=invalid),
          @moonsystemdoctor.MockPlatform::new(),
        )
        |> ignore
        false
      } catch {
        _ => true
      },
    )
  }
}

///|
async test "snapshot version and source take precedence over a matching inventory entry" {
  let snapshot =
    #|{"version":1,"status":"success","root":0,"modules":[{},{"name":"lib","version":"1.2.3+internal","source":{"kind":"local"}}],"edges":[{"from":0,"to":1,"name":"lib"}]}
  let source =
    #|{"schema_version":1,"inventory":{"lib":{"version":"1.0.0","source":"registry"}},"rules":[{"id":"dep","type":"dependency","package":"lib","constraint":"^1.0.0","source":"registry","snapshot":"tree.json"}]}
  let mock = @moonsystemdoctor.MockPlatform::new(files={ "tree.json": snapshot })
  let bad = @moonsystemdoctor.Configuration::parse(source, mock)
  assert_eq(
    bad.registry.run(bad.context(mock))[0].finding.code,
    "dependency_source",
  )
  let good = @moonsystemdoctor.Configuration::parse(
    source.replace_all(old="registry", new="local"),
    mock,
  )
  let result = good.registry.run(good.context(mock))[0].finding
  assert_eq(result.code, "dependency_satisfied")
  assert_eq(result.evidence[0].value, "1.2.3")
}

///|
async test "snapshot digest detects changed project manifests" {
  let snapshot = "{\"version\":1,\"status\":\"success\",\"root\":0,\"modules\":[{}, {\"name\":\"demo/lib\",\"version\":\"1.2.3\",\"source\":{\"kind\":\"registry\"}}],\"edges\":[{\"from\":0,\"to\":1,\"name\":\"demo/lib\"}]}"
  let source =
    #|{"schema_version":1,"rules":[{"id":"dep","type":"dependency","package":"demo/lib","constraint":"^1.0.0","snapshot":"tree.json","manifest":"moon.mod","manifest_sha256":"ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad"}]}
  for
    (manifest, expected) in [
      ("abc", "dependency_satisfied"),
      ("abcd", "dependency_snapshot_stale"),
    ] {
    let mock : &@moonsystemdoctor.Platform = @moonsystemdoctor.MockPlatform::new(files={
        "tree.json": snapshot,
        "moon.mod": manifest,
      },
    )
    let config = @moonsystemdoctor.Configuration::parse(source, mock)
    let results = config.registry.run(config.context(mock))
    assert_eq(results[0].finding.code, expected)
  }
}

///|
test "root is not its own direct dependency" {
  let source =
    #|{"version":1,"status":"success","root":0,"modules":[{"name":"lib","version":"1.0.0","source":{"kind":"local"}}],"edges":[{"from":0,"to":0,"name":"lib"}]}
  assert_true(
    try {
      @moonsystemdoctor.read_moon_dependency(source, "lib") |> ignore
      false
    } catch {
      _ => true
    },
  )
}
