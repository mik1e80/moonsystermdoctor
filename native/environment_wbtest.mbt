///|
test "Windows environment lookup normalizes mixed-case Path" {
  let facts = normalize_environment(
    { "Path": "C:\\Tools", "Home": "C:\\Users\\example" },
    true,
  )
  assert_eq(facts.get("PATH"), Some("C:\\Tools"))
  assert_eq(facts.get("HOME"), Some("C:\\Users\\example"))
  assert_eq(normalize_environment({ "Path": "value" }, false).get("PATH"), None)
}
