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
