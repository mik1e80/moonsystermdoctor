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
