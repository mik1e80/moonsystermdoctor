///|
test "JSON configuration validates syntax required fields types and allowed values" {
  let schema = [
    @moonsystemdoctor.field(["server", "mode"], Text, allowed=["local", "ci"]),
  ]
  assert_eq(
    @moonsystemdoctor.validate_configuration("{", schema).code,
    "config_parse",
  )
  assert_eq(
    @moonsystemdoctor.validate_configuration("{}", schema).code,
    "config_required",
  )
  assert_eq(
    @moonsystemdoctor.validate_configuration(
      "{\"server\":{\"mode\":1}}", schema,
    ).code,
    "config_type",
  )
  assert_eq(
    @moonsystemdoctor.validate_configuration(
      "{\"server\":{\"mode\":\"remote\"}}", schema,
    ).code,
    "config_value",
  )
  assert_eq(
    @moonsystemdoctor.validate_configuration(
      "{\"server\":{\"mode\":\"ci\"}}", schema,
    ).code,
    "config_valid",
  )
  assert_true(
    try {
      @moonsystemdoctor.validate_input("中文", max_bytes=3)
      false
    } catch {
      _ => true
    },
  )
}
