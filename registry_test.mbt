///|
test "registry rejects duplicate identifiers and isolates dependency arrays" {
  let registry = @moonsystemdoctor.Registry::new(max_rules=2)
  let deps = []
  registry.register(
    @moonsystemdoctor.rule(
      "custom",
      "test",
      _ => @moonsystemdoctor.finding(Passed, "ok", "ok"),
      dependencies=deps,
    ),
  )
  deps.push("unexpected")
  assert_eq(registry.get("custom").unwrap().dependencies.length(), 0)
  let duplicate = try {
    registry.register(registry.get("custom").unwrap())
    false
  } catch {
    _ => true
  }
  assert_true(duplicate)
  registry.set_enabled("custom", false)
  assert_false(registry.get("custom").unwrap().enabled)
  registry.unregister("custom")
  assert_eq(registry.list().length(), 0)
}
