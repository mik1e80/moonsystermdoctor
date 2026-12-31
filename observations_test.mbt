///|
async test "installed manifests and read failures are independent of inventory" {
  let source =
    #|{"schema_version":1,"inventory":{"a/b":"9.9.9"},"rules":[{"id":"x","type":"dependency","package":"a/b","source":"module_file","constraint":"^1.0.0","module_file":"moon.mod"}]}
  for
    (data, code) in [
      (
        "name = \"a/b\"\nversion = \"1.2.3\"\nimport {\n}", "dependency_satisfied",
      ),
      ("{\"name\":\"a/b\",\"version\":\"2.0.0\"}", "dependency_mismatch"),
      (
        "{\"name\":\"other\",\"version\":\"1.0.0\"}", "dependency_module_invalid",
      ),
      ("", "file_missing"),
      ("z".repeat(65537), "file_too_large"),
    ] {
    let files : Map[String, String] = Map([])
    if data != "" {
      files["moon.mod"] = data
    }
    let mock = @moonsystemdoctor.MockPlatform::new(files~)
    let cfg = @moonsystemdoctor.Configuration::parse(source, mock)
    assert_eq(cfg.registry.run(cfg.context(mock))[0].finding.code, code)
  }
}

///|
async test "snapshot traverses reachable paths only and exposes conflicts" {
  let graph =
    #|{"status":"success","version":1,"root":0,"modules":[{},{"name":"a"},{"name":"b","version":"1.0.0","source":{"kind":"registry"}},{"name":"b","version":"2.0.0","source":{"kind":"registry"}}],"edges":[{"from":0,"to":1,"name":"a"},{"from":1,"to":2,"name":"b"}]}
  let source =
    #|{"schema_version":1,"rules":[{"id":"x","type":"dependency","package":"b","constraint":"*","snapshot":"tree.json","transitive":true}]}
  assert_true(@moonsystemdoctor.read_moon_dependency(graph, "b") is None)
  for
    (text, code) in [
      (graph, "dependency_satisfied"),
      ("bad", "dependency_snapshot_invalid"),
      (
        graph.replace(
          old="2,\"name\":\"b\"}",
          new="2,\"name\":\"b\"},{\"from\":1,\"to\":3,\"name\":\"b\"}",
        ),
        "dependency_resolution_conflict",
      ),
    ] {
    let mock = @moonsystemdoctor.MockPlatform::new(files={ "tree.json": text })
    let cfg = @moonsystemdoctor.Configuration::parse(source, mock)
    let f = cfg.registry.run(cfg.context(mock))[0].finding
    assert_eq(f.code, code)
    if code == "dependency_satisfied" {
      assert_eq(f.evidence.last().unwrap().value, "a -> b")
    }
  }
}
