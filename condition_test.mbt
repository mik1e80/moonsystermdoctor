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
