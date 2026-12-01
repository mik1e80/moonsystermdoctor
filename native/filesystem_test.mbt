///|
async test "native root permits bounded project reads and rejects traversal" {
  let host = @native.Host::new(".")
  assert_eq(
    host.inspect(TypedFile("moon.mod", Read, RegularFile)).status.label(),
    "passed",
  )
  assert_eq(
    host.inspect(TypedFile("moon.mod", Exists, Directory)).code,
    "path_kind",
  )
  let contents = host.read("moon.mod")
  assert_true(contents.contains("mik1e80/moonsystemdoctor"))
  assert_eq(host.inspect(File("../outside", Read)).code, "path_unsafe")
  assert_eq(
    host.inspect(File("this-file-must-not-exist", Exists)).code,
    "file_missing",
  )
  assert_true(
    try {
      host.read("moon.mod", limit=4) |> ignore
      false
    } catch {
      _ => true
    },
  )
}
