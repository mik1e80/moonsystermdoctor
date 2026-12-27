///|
test "tool versions come from their own banner" {
  for
    (tool, output, expected) in [
      ("moon", "core 9.9.9\nmoon 0.1.20261023 (3778465)", "0.1.20261023"),
      ("moonc", "v0.10.17+d971670cd (2026-10-23)", "0.10.17"),
      ("git", "git version 2.52.0.windows.1", "2.52.0"),
      ("git", "git version unknown\ngit version 2.50.0", "2.50.0"),
      ("node", "v22.4.1", "22.4.1"),
      ("npm", "10.2.1", "10.2.1"),
      ("python3", "Python 3.12.2", "3.12.2"),
      ("cargo", "cargo 1.81.0 (abc)", "1.81.0"),
      ("rustc", "rustc 1.81.0 (abc)", "1.81.0"),
      ("java", "openjdk version \"21.0.2\" 2024", "21.0.2"),
      ("java", "java version \"17\"", "17.0.0"),
      ("go", "go version go1.24 linux/amd64", "1.24.0"),
      ("cmake", "cmake version 3.29.1", "3.29.1"),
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
  assert_true(absolute_tool_directory("\\\\?\\C:\\tools", true))
  assert_false(absolute_tool_directory("\\\\?\\GLOBALROOT\\Device", true))
  assert_false(absolute_tool_directory("C:tools", true))
  assert_false(absolute_tool_directory("\\tools", true))
  assert_false(absolute_tool_directory("C:/tools:stream", true))
  assert_false(absolute_tool_directory("//server/share", true))
  assert_true(absolute_tool_directory("/usr/bin", false))
}

///|
test "tool floors compare prereleases by precedence" {
  let floor = @doctor.Requirement::parse(">=0.10.7")
  assert_true(
    tool_accepts(floor, @doctor.Version::parse("1.0.0-rc1+3c0520448")),
  )
  assert_false(tool_accepts(floor, @doctor.Version::parse("0.10.7-rc1")))
}

///|
async test "skip a directory posing as a tool and search a long trusted directory" {
  let root = @fs.tmpdir(prefix="msd-tools-")
  defer @fs.rmdir(root, recursive=true)
  let windows = @async.platform is Windows
  let sep = if windows { "\\" } else { "/" }
  let tool = if windows { "git.exe" } else { "git" }
  let first = @fs.realpath(root)
  @fs.mkdir(first + sep + tool)
  let mut second = if windows { windows_extended_path(first) } else { first }
  let dirs = []
  defer (for dir in dirs.rev_iter() {
    @fs.rmdir(dir)
  })
  for i in 0..<5 {
    second += sep +
      "test-\{i}-01234567890123456789012345678901234567890123456789"
    @fs.mkdir(second)
    dirs.push(second)
  }
  let file = second + sep + tool
  @fs.write_file(file, "test only")
  defer @fs.remove(file)
  if !windows {
    @fs.chmod(file, 0o700)
  }
  let host = Host::with_trusted_tools(root, [first, second])
  assert_true(host.find_tool("git") is Some(_))
}
