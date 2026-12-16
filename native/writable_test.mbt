///|
async test "write permission observation agrees with an isolated temporary file" {
  let dir = @fs.tmpdir(prefix="moonsystemdoctor-")
  defer @fs.rmdir(dir, recursive=true)
  let path = dir + "/probe.txt"
  @fs.write_file(path, "initial")
  let host = @native.Host::new(dir)
  assert_eq(host.inspect(File("missing.txt", Write)).code, "file_missing")
  assert_false(@fs.exists(dir + "/missing.txt"))
  assert_eq(
    host.inspect(TypedFile("probe.txt", Write, RegularFile)).status.label(),
    "passed",
  )
  assert_eq(host.read("probe.txt"), "initial")
  @fs.write_file(path, "updated")
  assert_eq(host.read("probe.txt"), "updated")
}
