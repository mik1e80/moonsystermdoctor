///|
test "configuration bounds and cross-field requirements report the JSON pointer" {
  let schemas = [
    @moonsystemdoctor.field(
      ["server", "port"],
      Number,
      minimum=1.0,
      maximum=65535.0,
      requires=[["server", "host"]],
    ),
  ]
  let outside = @moonsystemdoctor.validate_configuration(
    "{\"server\":{\"port\":65536}}", schemas,
  )
  assert_eq(outside.code, "config_range")
  assert_eq(outside.evidence[0].value, "/server/port")
  assert_eq(
    @moonsystemdoctor.validate_configuration(
      "{\"server\":{\"port\":443}}", schemas,
    ).code,
    "config_dependency",
  )
  assert_eq(
    @moonsystemdoctor.validate_configuration(
      "{\"server\":{\"port\":443,\"host\":\"localhost\"}}", schemas,
    ).code,
    "config_valid",
  )
}

///|
test "invalid field declarations are rejected even when the checked field is absent" {
  let missing = @moonsystemdoctor.field(["missing"], Text)
  for
    invalid in [
      @moonsystemdoctor.field(["optional"], Number, required=false, allowed=[
        "one",
      ]),
      @moonsystemdoctor.field(
        ["optional"],
        Number,
        required=false,
        minimum=0.0 / 0.0,
      ),
      @moonsystemdoctor.field(
        ["optional"],
        Number,
        required=false,
        maximum=1.0 / 0.0,
      ),
    ] {
    let result = @moonsystemdoctor.validate_configuration("{}", [
      missing, invalid,
    ])
    assert_eq(result.code, "config_schema")
    assert_eq(result.evidence[0].value, "/optional")
  }
  let infinite : Json = { "value": Json::number(1.0 / 0.0) }
  assert_eq(
    @moonsystemdoctor.validate_configuration_value(infinite, [
      @moonsystemdoctor.field(["value"], Number, minimum=0.0),
    ]).code,
    "config_range",
  )
}

///|
test "declarative configurations reject invalid field declarations at load time" {
  let mock : &@moonsystemdoctor.Platform = @moonsystemdoctor.MockPlatform::new()
  let config =
    #|{"schema_version":1,"rules":[{"id":"settings","type":"configuration","path":"settings.json","fields":[{"path":["optional"],"type":"number","required":false,"allowed":["one"]}]}]}
  assert_true(
    try {
      @moonsystemdoctor.Configuration::parse(config, mock) |> ignore
      false
    } catch {
      _ => true
    },
  )
}
