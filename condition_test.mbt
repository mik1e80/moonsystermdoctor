///|
test "conditions compose and enforce depth even on unreachable branches" {
  let condition : @moonsystemdoctor.Condition = All([
    Present("HOME"),
    Not(Equals("mode", "production")),
  ])
  assert_true(condition.evaluate({ "HOME": "/home/user" }))
  let nested : @moonsystemdoctor.Condition = Any([Always, Not(Not(Always))])
  assert_true(
    try {
      nested.evaluate(Map([]), max_depth=2) |> ignore
      false
    } catch {
      _ => true
    },
  )
  assert_false(condition.evaluate(Map([])))
}

///|
test "configuration counts all condition nodes before scheduling" {
  let platform = @moonsystemdoctor.MockPlatform::new()
  let leaf : Json = { "present": "MISSING" }
  // One root, 16 groups and 15 * 63 + 62 leaves make exactly 1024.
  // The first missing fact already makes the outer all false.
  for last_size in [62, 63] {
    let groups : Array[Json] = Array::make(15, {
      "all": Json::array(Array::make(63, leaf)),
    })
    groups.push({ "all": Json::array(Array::make(last_size, leaf)) })
    let source : Json = {
      "schema_version": 1,
      "rules": [
        {
          "id": "host",
          "type": "platform",
          "when": { "all": Json::array(groups) },
        },
      ],
    }
    let error = try {
      ignore(
        @moonsystemdoctor.Configuration::parse(source.stringify(), platform),
      )
      None
    } catch {
      @moonsystemdoctor.DoctorError(message) => Some(message)
    }
    assert_eq(
      error,
      if last_size == 62 {
        None
      } else {
        Some("condition complexity exceeded")
      },
    )
  }
}
