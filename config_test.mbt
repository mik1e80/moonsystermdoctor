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
