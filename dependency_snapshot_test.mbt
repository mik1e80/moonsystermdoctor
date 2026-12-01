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
