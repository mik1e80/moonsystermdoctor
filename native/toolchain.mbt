///|
fn absolute_tool_directory(directory : String, windows : Bool) -> Bool {
  if !windows {
    return directory.has_prefix("/")
  }
  let directory = directory[:]
    .strip_prefix("\\\\?\\")
    .unwrap_or(directory[:])
    .to_owned()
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
    let candidate = directory
      .trim_end(chars=if windows { "/\\" } else { "/" })
      .to_owned() +
      (if windows { "\\" } else { "/" }) +
      name +
      (if windows { ".exe" } else { "" })
    let candidate = if windows && candidate.length() >= 248 {
      windows_extended_path(candidate)
    } else {
      candidate
    }
    if @fs.exists(candidate) &&
      @fs.kind(candidate) == Regular &&
      @fs.can_execute(candidate) {
      let canonical = canonical_host_path(candidate)
      if self.trusted_tool_dirs.is_empty() ||
        self.trusted_tool_dirs.iter().any(root => within_root(root, canonical)) {
        return Some(canonical)
      }
    }
  }
  None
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
      "node" => if line.has_prefix("v") { Some(line) } else { None }
      "npm" => Some(line)
      "python" | "python3" => line.strip_prefix("Python ")
      "cargo" => line.strip_prefix("cargo ")
      "rustc" => line.strip_prefix("rustc ")
      "go" => line.strip_prefix("go version go")
      "cmake" => line.strip_prefix("cmake version ")
      "java" =>
        ["openjdk ", "java ", "openjdk version ", "java version "]
        .iter()
        .filter_map(p => line.strip_prefix(p))
        .filter(t => !t.has_prefix("version "))
        .next()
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
      let candidate = if name == "java" || name == "go" {
        let raw = candidate.trim(chars="\"").to_owned()
        match raw.split(".").count() {
          1 => raw + ".0.0"
          2 => raw + ".0"
          _ => raw
        }
      } else {
        candidate
      }
      let parsed = Some(@doctor.Version::parse(candidate)) catch { _ => None }
      if parsed is Some(_) {
        return parsed
      }
    }
  }
  None
}

///|
fn tool_accepts(
  requirement : @doctor.Requirement,
  version : @doctor.Version,
) -> Bool {
  if requirement.lower is Some((floor, true)) &&
    requirement.upper is None &&
    floor.prerelease.is_empty() {
    return version.compare(floor) >= 0
  }
  requirement.accepts(version)
}

///|
async fn Host::tool_probe(
  self : Host,
  name : String,
  constraint : String,
) -> @doctor.Finding {
  let extended = [
    "node", "npm", "python", "python3", "cargo", "rustc", "go", "cmake", "java",
  ].contains(name)
  if extended && self.trusted_tool_dirs.is_empty() {
    return @doctor.finding(
      Error,
      "tool_trust_required",
      "Extended probes require explicit trusted tools",
      remediation="Use --trusted-tools with an absolute directory containing the installed tool",
    )
  }
  if name == "go" && self.snapshot.get("GOTOOLCHAIN") != Some("local") {
    return @doctor.finding(
      Error,
      "tool_policy",
      "Go toolchain auto-selection must be disabled",
      remediation="Set GOTOOLCHAIN=local before invoking Doctor",
    )
  }
  if !extended && !["moon", "moonc", "git", "cc", "clang", "gcc"].contains(name) {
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
        "Tool was not found in the selected directories",
        remediation="Check the trusted directory or absolute PATH entries for an executable file",
      )
    Some(path) => path
  }
  let option = match name {
    "moon" | "go" => "version"
    "java" => "-version"
    "moonc" => "-v"
    _ => "--version"
  }
  let cwd = if extended { self.trusted_tool_dirs[0] } else { self.root }
  let output = version_output(executable, option, cwd) catch {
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
    Some(version) => {
      let mut observed = "\{version.major}.\{version.minor}.\{version.patch}"
      if !version.prerelease.is_empty() {
        observed += "-" + version.prerelease.join(".")
      }
      let evidence : Array[@doctor.Evidence] = [
        { key: "tool", value: name, sensitive: false, },
        { key: "observed_version", value: observed, sensitive: false, },
        { key: "requirement", value: constraint, sensitive: false, },
      ]
      if tool_accepts(requirement, version) {
        @doctor.finding(
          Passed,
          "tool_ready",
          "Tool executed successfully and meets its version requirement",
          evidence~,
        )
      } else {
        @doctor.finding(
          Failed,
          "tool_version",
          "Tool executed but its version is outside the requirement",
          evidence~,
          remediation="Select a version matching the requirement, verify \{name} \{option} in the selected directory, then repeat doctor check",
        )
      }
    }
  }
}
