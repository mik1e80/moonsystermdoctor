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

///|
test "schema errors precede optional values and syntax positions stay numeric" {
  let invalid = @moonsystemdoctor.field(["n"], Number, required=false, allowed=[
    "one",
  ])
  for input in ["{}", "{\"n\":1}"] {
    assert_eq(
      @moonsystemdoctor.validate_configuration(input, [invalid]).code,
      "config_schema",
    )
    assert_eq(
      @moonsystemdoctor.validate_configuration(input, [
        @moonsystemdoctor.field(["n"], Number, required=false),
      ]).code,
      "config_valid",
    )
  }
  let bad = @moonsystemdoctor.validate_configuration("{\n  !}", [])
  assert_eq(bad.evidence.map(e => e.value), ["2", "2"])
  let duplicate = @moonsystemdoctor.validate_configuration(
    "{\"a\":0,\"a\":1}",
    [],
  )
  assert_eq(duplicate.code, "config_parse")
  assert_eq(duplicate.evidence.map(e => e.value), ["1", "7"])
  let mut nested = "0"
  for _ in 0..<31 {
    nested = "[" + nested + "]"
  }
  assert_eq(
    @moonsystemdoctor.validate_configuration("{\"x\":" + nested + "}", []).code,
    "config_valid",
  )
  assert_eq(
    @moonsystemdoctor.validate_configuration("{\"x\":[" + nested + "]}", []).code,
    "config_limit",
  )
}
