///|
async test "native denies symlink escape loops and special files on Unix" {
  if @async.platform is Windows {
    return
  }
  @fs.mkdir("_build/boundary", recursive=true, allow_exist=true)
  let host = @native.Host::new("_build/boundary")
  @fs.symlink(target="../..", "_build/boundary/escape", force_symlink=true)
  @fs.symlink(target="loop", "_build/boundary/loop", force_symlink=true)
  assert_eq(host.inspect(File("escape/moon.mod", Read)).code, "path_access")
  assert_eq(host.inspect(File("loop", Exists)).code, "path_access")
}
