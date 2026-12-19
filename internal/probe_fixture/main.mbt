///|
extern "c" fn exit(code : Int32) -> Unit = "exit"

///|
#borrow(path)
extern "c" fn spawn_child(path : Bytes, parent : Bool) -> Bool = "msd_fixture_spawn"

///|
async fn main {
  let args = @env.args()
  if args.get(1) == Some("control") {
    // Run a parent which exits immediately, outside Doctor's containment.
    if !spawn_child(@utf8.encode(args[0]), true) {
      fail("control launch failed")
    }
    @async.with_timeout(8000, () => {
      while !@fs.exists("child-survived") {
        @async.sleep(30)
      }
    })
    return
  }
  if args.get(1) == Some("child") {
    @fs.write_file("child-started", "ready")
    @async.sleep(3800)
    @fs.write_file("child-survived", "unexpected")
    return
  }
  if !spawn_child(@utf8.encode(args[0]), false) {
    fail("fixture could not launch child")
  }
  @async.with_timeout(3000, () => {
    while !@fs.exists("child-started") {
      @async.sleep(10)
    }
  })
  if @fs.exists("wait-for-timeout") {
    @async.sleep(8000)
  }
  if @fs.exists("overflow-output") {
    @stdio.stdout.write(String::make(16385, 'x'))
    @async.sleep(8000)
  }
  println("git version 2.50.0")
  exit(0)
}
