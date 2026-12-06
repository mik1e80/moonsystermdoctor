///|
extern "c" fn exit(code : Int32) -> Unit = "exit"

///|
async fn main {
  let args = @env.args()
  if args.get(1) == Some("child") {
    @fs.write_file("child-started", "ready")
    @async.sleep(3800)
    @fs.write_file("child-survived", "unexpected")
    return
  }
  @async.with_task_group(group => {
    @process.spawn(group, args[0], ["child"], no_console_window=true) |> ignore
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
  })
}
