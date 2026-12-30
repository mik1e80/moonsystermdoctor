///|
async test "native denies symlink escapes and loops on Unix" {
  if @async.platform is Windows {
    return
  }
  // Every run owns a fresh fixture. Remove links explicitly before removing
  // directories so a failed assertion never leaves stale symlink fixtures.
  let base = @fs.tmpdir(prefix="msd-boundary-")
  defer @fs.rmdir(base)
  let root = base + "/root"
  @fs.mkdir(root)
  defer @fs.rmdir(root)
  let outside = base + "/outside.txt"
  @fs.write_file(outside, "outside fixture")
  defer @fs.remove(outside)
  @fs.symlink(target="../outside.txt", root + "/escape", force_symlink=true)
  defer @fs.remove(root + "/escape")
  @fs.symlink(target="loop", root + "/loop", force_symlink=true)
  defer @fs.remove(root + "/loop")
  let host = @native.Host::new(root)
  assert_eq(host.inspect(File("escape", Read)).code, "path_access")
  assert_eq(host.inspect(File("loop", Exists)).code, "path_access")
  assert_true(
    try {
      host.read("escape") |> ignore
      false
    } catch {
      _ => true
    },
  )
}
