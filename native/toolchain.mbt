///|
fn absolute_tool_directory(directory : String, windows : Bool) -> Bool {
  if !windows {
    return directory.has_prefix("/")
  }
  match directory.to_array() {
    [drive, ':', '/' | '\\', ..] =>
      drive.is_ascii_alphabetic() && !directory[2:].contains(":")
    _ => false
  }
}

///|
async fn Host::find_tool(self : Host, name : String) -> String? {
  let windows = @async.platform is Windows
  let separator = if windows { ";" } else { ":" }
  let directories = if self.trusted_tool_dirs.is_empty() {
    self.snapshot
    .get("PATH")
    .unwrap_or("")
    .split(separator)
    .map(part => part.trim(chars="\"").to_owned())
  } else {
    self.trusted_tool_dirs.iter()
  }
  for directory in directories {
    // Ignore relative PATH entries. Explicit trusted directories replace PATH.
    if self.trusted_tool_dirs.is_empty() &&
      !absolute_tool_directory(directory, windows) {
      continue
    }
    let candidate = directory + "/" + name + (if windows { ".exe" } else { "" })
    if @fs.exists(candidate) && @fs.can_execute(candidate) {
      let canonical = @fs.realpath(candidate)
      if self.trusted_tool_dirs.is_empty() ||
        self.trusted_tool_dirs.iter().any(root => within_root(root, canonical)) {
        return Some(canonical)
      }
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
  for raw in output.split("\n") {
    let line = raw.trim()
    let version = match name {
      "moon" => line.strip_prefix("moon ")
      "moonc" =>
        if line.has_prefix("v") {
          Some(line)
        } else {
          line.strip_prefix("moonc ")
        }
      "git" => line.strip_prefix("git version ")
      "clang" | "cc" | "gcc" => {
        let clang = if name != "gcc" {
          [
            "clang version ", "Apple clang version ", "Ubuntu clang version ", "Debian clang version ",
          ]
          .iter()
          .filter_map(prefix => line.strip_prefix(prefix))
          .next()
        } else {
          None
        }
        match clang {
          Some(_) => clang
          None if name != "clang" =>
            match line.split_once(" ") {
              Some((exe, tail)) if exe == "gcc" || exe == "cc" =>
                if tail.has_prefix("(") {
                  tail.split_once(") ").map(pair => pair.1)
                } else {
                  Some(tail)
                }
              _ => None
            }
          None => None
        }
      }
      _ => None
    }
    if version is Some(version) &&
      version.trim().split(" ").next() is Some(token) {
      let candidate = token.strip_prefix("v").unwrap_or(token).to_owned()
      let candidate = if name == "git" {
        // Git for Windows appends ".windows.N" to the release.
        candidate
        .split_once(".windows.")
        .map(pair => pair.0.to_owned())
        .unwrap_or(candidate)
      } else {
        candidate
      }
      return Some(@doctor.Version::parse(candidate)) catch { _ => None }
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
