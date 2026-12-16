///|
#external
priv type VersionProcess

///|
#borrow(executable, option, cwd)
extern "c" fn VersionProcess::start(
  executable : Bytes,
  option : Bytes,
  cwd : Bytes,
) -> VersionProcess = "msd_version_start"

///|
extern "c" fn VersionProcess::valid(self : VersionProcess) -> Bool = "msd_version_valid"

///|
#borrow(buffer)
extern "c" fn VersionProcess::read(
  self : VersionProcess,
  buffer : FixedArray[Byte],
  offset : Int32,
  capacity : Int32,
) -> Int32 = "msd_version_read"

///|
extern "c" fn VersionProcess::status(self : VersionProcess) -> Int32 = "msd_version_status"

///|
extern "c" fn VersionProcess::close(self : VersionProcess) -> Unit = "msd_version_close"

///|
/// The native process owns its group and a combined stdout/stderr pipe. Drain
/// only what is already available and yield while the tool is still running.
async fn version_output(
  executable : String,
  option : String,
  cwd : String,
) -> (Int32, String) {
  let process = VersionProcess::start(
    @utf8.encode(executable),
    @utf8.encode(option),
    @utf8.encode(cwd),
  )
  if !process.valid() {
    raise @doctor.DoctorError("could not start contained version process")
  }
  defer process.close()
  let limit = 16384
  let buffer : FixedArray[Byte] = FixedArray::make(limit + 1, b'\x00')
  let mut used = 0
  let mut status = -1
  for ;; {
    let count = process.read(buffer, used, buffer.length())
    if count < 0 {
      raise @doctor.DoctorError("could not read version process output")
    }
    used += count
    if used > limit {
      raise @doctor.DoctorError("tool output exceeded limit")
    }
    if status >= 0 {
      if count == 0 {
        return (status, @utf8.decode(Bytes::makei(used, i => buffer[i])))
      }
      continue
    }
    status = process.status()
    if status == -2 {
      raise @doctor.DoctorError("could not observe version process exit")
    }
    if status < 0 {
      @async.sleep(10)
    }
  }
}
