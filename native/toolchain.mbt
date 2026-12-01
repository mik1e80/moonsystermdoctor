///|
async fn Host::find_tool(self : Host, name : String) -> String? {
  let windows = @async.platform is Windows
  let separator = if windows { ";" } else { ":" }
  for directory in self.snapshot.get("PATH").unwrap_or("").split(separator) {
    let directory = directory.trim(chars="\"").to_owned()
    // Never implicitly execute from the project or relative PATH entries.
    if directory.is_empty() ||
      !(directory.has_prefix("/") || (windows && directory.contains(":"))) {
      continue
    }
    let candidate = directory + "/" + name + (if windows { ".exe" } else { "" })
    if @fs.exists(candidate) && @fs.can_execute(candidate) {
      return Some(@fs.realpath(candidate))
    }
  }
  None
}

///|
/// Fixed argument vectors only. Both output streams share a bounded pipe.
async fn version_output(
  executable : String,
  args : Array[String],
  cwd : String,
) -> (Int32, String) {
  @async.with_task_group() <| group => {
    let (reader, writer) = @process.read_from_process()
    defer reader.close()
    let child = group.spawn(() => {
      @process.run(
        executable,
        args,
        stdout=writer,
        stderr=writer,
        cwd~,
        no_console_window=true,
        cancel_handler=@process.hard_cancel(),
      )
    })
    let buffer : FixedArray[Byte] = FixedArray::make(16385, b'\x00')
    let mut used = 0
    while used < buffer.length() {
      let count = reader.read(
        buffer,
        offset=used,
        max_len=buffer.length() - used,
      )
      if count == 0 {
        break
      }
      used += count
    }
    if used > 16384 {
      raise @doctor.DoctorError("tool output exceeded limit")
    }
    let text = @utf8.decode(Bytes::makei(used, i => buffer[i]))
    (child.wait(), text)
  }
}

///|
fn observed_version(name : String, output : String) -> @doctor.Version? {
  for
    token in output
    .replace_all(old="\n", new=" ")
    .replace_all(old="\r", new=" ")
    .split(" ") {
    let candidate = token.trim(chars="(),v").to_owned()
    let candidate = if name == "git" {
      let fields = candidate.split(".").collect()
      if fields.length() >= 3 {
        "\{fields[0]}.\{fields[1]}.\{fields[2]}"
      } else {
        candidate
      }
    } else {
      candidate
    }
    let parsed = Some(@doctor.Version::parse(candidate)) catch { _ => None }
    if parsed is Some(version) {
      return Some(version)
    }
  }
  None
}

///|
async fn Host::tool_probe(
  self : Host,
  name : String,
  constraint : String,
) -> @doctor.Finding {
  if !["moon", "moonc", "git", "cc", "clang", "gcc"].contains(name) {
    return @doctor.finding(
      Error,
      "tool_denied",
      "Tool is outside the fixed version-probe allowlist",
    )
  }
  let requirement = @doctor.Requirement::parse(constraint)
  if requirement.conflicts() {
    return @doctor.finding(
      Failed,
      "tool_conflict",
      "Tool version requirement is contradictory",
    )
  }
  let executable = match self.find_tool(name) {
    None =>
      return @doctor.finding(
        Failed,
        "tool_missing",
        "Tool was not found in absolute PATH entries",
        remediation="Install the required tool and verify PATH",
      )
    Some(path) => path
  }
  let args = match name {
    "moon" => ["version"]
    "moonc" => ["-v"]
    _ => ["--version"]
  }
  let output = version_output(executable, args, self.root) catch {
    err => {
      if @async.is_being_cancelled() {
        raise err
      }
      return @doctor.finding(
        Error,
        "tool_execution",
        "Tool version command could not complete safely",
      )
    }
  }
  if output.0 != 0 {
    return @doctor.finding(
      Failed,
      "tool_exit",
      "Tool version command exited unsuccessfully",
      remediation="Verify the tool installation can run",
    )
  }
  match observed_version(name, output.1) {
    None =>
      @doctor.finding(
        Error,
        "tool_version_parse",
        "Tool output has no recognized semantic version",
      )
    Some(version) =>
      if requirement.accepts(version) {
        @doctor.finding(
          Passed,
          "tool_ready",
          "Tool executed successfully and meets its version requirement",
        )
      } else {
        @doctor.finding(
          Failed,
          "tool_version",
          "Tool executed but its version is outside the requirement",
          remediation="Select a compatible toolchain version",
        )
      }
  }
}
