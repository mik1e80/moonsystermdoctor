///|
test "tool versions come from their own banner" {
  for
    (tool, output, expected) in [
      ("moon", "core 9.9.9\nmoon 0.1.20261023 (3778465)", "0.1.20261023"),
      ("moonc", "v0.10.17+d971670cd (2026-10-23)", "0.10.17"),
      ("git", "git version 2.52.0.windows.1", "2.52.0"),
      ("clang", "Apple clang version 17.0.0 (clang-1700.0.13.3)", "17.0.0"),
      ("cc", "cc (Ubuntu 13.3.0-6ubuntu2) 13.3.0", "13.3.0"),
    ] {
    let version = observed_version(tool, output).unwrap()
    assert_eq(version.compare(@doctor.Version::parse(expected)), 0)
  }
  assert_true(observed_version("git", "unrelated program 9.9.9") is None)
}

///|
test "tool directories distinguish drive-relative and absolute paths" {
  assert_true(absolute_tool_directory("C:\\tools", true))
  assert_true(absolute_tool_directory("C:/tools", true))
  assert_false(absolute_tool_directory("C:tools", true))
  assert_false(absolute_tool_directory("\\tools", true))
  assert_false(absolute_tool_directory("C:/tools:stream", true))
  assert_false(absolute_tool_directory("//server/share", true))
  assert_true(absolute_tool_directory("/usr/bin", false))
}
