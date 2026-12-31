///|
/// A root-scoped native adapter. Symlinks under the root are rejected.
pub struct Host {
  root : String
  snapshot : Map[String, String]
  priv trusted_tool_dirs : Array[String]
}

///|
pub async fn Host::new(root : String) -> Host {
  Host::with_trusted_tools(root, [])
}

///|
/// When nonempty, these absolute directories replace PATH for version probes.
pub async fn Host::with_trusted_tools(
  root : String,
  trusted_tool_dirs : Array[String],
) -> Host {
  let root = canonical_host_path(root)
  if @fs.kind(root) != Directory {
    raise @doctor.DoctorError("diagnostic root must be a directory")
  }
  let facts = normalize_environment(
    @env.get_env_vars(),
    @async.platform is Windows,
  )
  facts["doctor.os"] = match @async.platform {
    Linux => "linux"
    MacOS => "macos"
    Windows => "windows"
  }
  facts["doctor.backend"] = "native"
  facts["doctor.os_version"] = @utf8.decode_lossy(os_version()[:])
  facts["doctor.arch"] = match architecture() {
    1 => "x86_64"
    2 => "aarch64"
    3 => "x86"
    4 => "arm"
    _ => "unknown"
  }
  let trusted = []
  for directory in trusted_tool_dirs {
    if !absolute_tool_directory(directory, @async.platform is Windows) {
      raise @doctor.DoctorError("trusted tool directory must be absolute")
    }
    let canonical = canonical_host_path(directory)
    if @fs.kind(canonical) != Directory {
      raise @doctor.DoctorError("trusted tool path must be a directory")
    }
    trusted.push(canonical)
  }
  { root, snapshot: facts, trusted_tool_dirs: trusted, }
}

///|
fn normalize_environment(
  source : Map[String, String],
  windows : Bool,
) -> Map[String, String] {
  let facts = source.copy()
  if windows {
    for key, value in source {
      facts[key.to_upper()] = value
    }
  }
  facts
}

///|
fn within_root(root : String, target : String) -> Bool {
  let root = root.replace_all(old="\\", new="/").trim_end(chars="/").to_owned()
  let target = target.replace_all(old="\\", new="/")
  let (root, target) = if @async.platform is Windows {
    (windows_path_key(root), windows_path_key(target))
  } else {
    (root, target)
  }
  target == root || target.has_prefix(root + "/")
}

///|
fn windows_path_key(path : String) -> String {
  let lower = path.to_lower()
  if lower[:].strip_prefix("//?/unc/") is Some(unc) {
    "//" + unc.to_owned()
  } else {
    lower[:].strip_prefix("//?/").unwrap_or(lower[:]).to_owned()
  }
}

///|
async fn canonical_host_path(path : String) -> String {
  if !(@async.platform is Windows) {
    return @fs.realpath(path)
  }
  let input = if absolute_tool_directory(path, true) && path.length() >= 248 {
    windows_extended_path(path)
  } else {
    path
  }
  let real = @fs.realpath(input)
  if real.length() >= 248 {
    windows_extended_path(real)
  } else {
    real
  }
}

///|
fn windows_extended_path(path : String) -> String {
  let path = path.replace_all(old="/", new="\\")
  if path.has_prefix("\\\\?\\") {
    path
  } else if path.has_prefix("\\\\") {
    "\\\\?\\UNC\\" + path[2:].to_owned()
  } else {
    "\\\\?\\" + path
  }
}

///|
async fn Host::resolve(self : Host, relative : String) -> String? {
  if !@doctor.safe_relative(relative) {
    raise @doctor.DoctorError("unsafe relative path")
  }
  let normalized = relative.replace_all(old="\\", new="/")
  let windows = @async.platform is Windows
  let mut current = if windows {
    windows_extended_path(self.root)
  } else {
    self.root
  }
  let separator = if windows { "\\" } else { "/" }
  for part in normalized.split("/") {
    if !current.has_suffix(separator) {
      current += separator
    }
    current += part.to_owned()
    if windows {
      match windows_path_state(@utf8.encode(current)) {
        -1 => return None
        -2 => raise @doctor.DoctorError("path attributes could not be read")
        2 => raise @doctor.DoctorError("reparse points are not allowed")
        _ => continue
      }
    }
    let observed = Ok(@fs.kind(current, follow_symlink=false)) catch {
      err => Err(err)
    }
    let kind = match observed {
      Ok(kind) => kind
      Err(err) => {
        if @async.is_being_cancelled() {
          raise err
        }
        match err {
          @os_error.OSError(_) as os if os.is_EACCES() =>
            raise @doctor.DoctorError("access denied")
          _ => ()
        }
        if !@fs.exists(current) {
          return None
        }
        raise err
      }
    }
    if kind == SymLink {
      raise @doctor.DoctorError("symbolic links are not allowed")
    }
    if kind != Regular && kind != Directory {
      raise @doctor.DoctorError("special files are not allowed")
    }
  }
  let observed = @fs.realpath(current)
  let real = if windows { windows_extended_path(observed) } else { observed }
  if !within_root(self.root, real) {
    raise @doctor.DoctorError("path escapes diagnostic root")
  }
  Some(real)
}

///|
pub async fn Host::read(
  self : Host,
  relative : String,
  limit~ : Int32 = 65536,
) -> String {
  if limit < 1 || limit > 1048576 {
    raise @doctor.DoctorError("invalid file size limit")
  }
  if !@doctor.safe_relative(relative) {
    raise @doctor.DoctorError("unsafe relative path")
  }
  // Retain the adapter's early policy checks. The native open enforces the
  // read boundary independently of these checks and reads the opened object.
  self
  .resolve(relative)
  .unwrap_or_else(() => raise @doctor.DoctorError("file is missing"))
  |> ignore
  let buffer : FixedArray[Byte] = FixedArray::make(limit + 1, b'\x00')
  let used = read_rooted_file(
    @utf8.encode(self.root),
    @utf8.encode(relative.replace_all(old="\\", new="/")),
    buffer,
    buffer.length(),
  )
  if used < 0 {
    // Recheck via the existing root-scoped probe for actionable diagnostics.
    // An access check never grants permission to retry the failed read.
    let probe = self.file_probe(relative, Read, expected=RegularFile)
    match probe.code {
      "file_permission" => raise @doctor.DoctorError("access denied")
      "file_missing" => raise @doctor.DoctorError("file is missing")
      "path_kind" => raise @doctor.DoctorError("special files are not allowed")
      _ => ()
    }
    raise @doctor.DoctorError("file could not be safely opened or read")
  }
  if used > limit {
    raise @doctor.DoctorError("file exceeds size limit")
  }
  @utf8.decode(Bytes::makei(used, i => buffer[i])) catch {
    _ => raise @doctor.DoctorError("invalid UTF-8 file")
  }
}

///|
#borrow(root, relative, buffer)
extern "c" fn read_rooted_file(
  root : Bytes,
  relative : Bytes,
  buffer : FixedArray[Byte],
  capacity : Int32,
) -> Int32 = "msd_read_rooted_file"

///|
#borrow(path)
extern "c" fn windows_path_state(path : Bytes) -> Int32 = "msd_windows_path_state"

///|
#borrow(path)
extern "c" fn windows_path_access(path : Bytes, mode : Int32) -> Bool = "msd_windows_path_access"

///|
async fn Host::file_probe(
  self : Host,
  relative : String,
  access : @doctor.Access,
  expected? : @doctor.PathKind,
) -> @doctor.Finding {
  if !@doctor.safe_relative(relative) {
    return @doctor.finding(
      Failed,
      "path_unsafe",
      "Path is outside the allowed relative-path policy",
    )
  }
  let path = self.resolve(relative) catch {
    err => {
      if @async.is_being_cancelled() {
        raise err
      }
      return @doctor.finding(
        Error,
        "path_access",
        "Path could not be safely resolved",
        remediation="Check symlinks, permissions and the diagnostic root",
      )
    }
  }
  let path = match path {
    None =>
      return @doctor.finding(Failed, "file_missing", "Required path is absent")
    Some(path) => path
  }
  if expected is Some(expected) {
    let matches = if @async.platform is Windows {
      match (expected, windows_path_state(@utf8.encode(path))) {
        (RegularFile, 0) | (Directory, 1) => true
        _ => false
      }
    } else {
      match (expected, @fs.kind(path, follow_symlink=false)) {
        (RegularFile, Regular) | (Directory, Directory) => true
        _ => false
      }
    }
    if !matches {
      return @doctor.finding(
        Failed,
        "path_kind",
        "Path does not have the required type",
        remediation="Check whether the configured path should be a directory or a regular file",
      )
    }
  }
  let allowed = match access {
    Exists => true
    Read if @async.platform is Windows =>
      windows_path_access(@utf8.encode(path), 0)
    Write if @async.platform is Windows =>
      windows_path_access(@utf8.encode(path), 1)
    Execute if @async.platform is Windows =>
      @fs.can_execute(path) && windows_path_access(@utf8.encode(path), 2)
    Read => @fs.can_read(path)
    Write => @fs.can_write(path)
    Execute => @fs.can_execute(path)
  }
  if allowed {
    @doctor.finding(
      Passed,
      "file_accessible",
      "Requested path access is available",
    )
  } else {
    @doctor.finding(
      Failed,
      "file_permission",
      "Requested access permission is unavailable",
      remediation="Check access rights for the current user",
    )
  }
}

///|
pub impl @doctor.Platform for Host with fn facts(self) {
  self.snapshot.copy()
}

///|
pub impl @doctor.Platform for Host with fn read_text(self, path, limit) {
  self.read(path, limit~)
}

///|
pub impl @doctor.Platform for Host with fn inspect(self, probe) {
  match probe {
    File(path, mode) => self.file_probe(path, mode)
    TypedFile(path, mode, kind) => self.file_probe(path, mode, expected=kind)
    DiskAt(path, minimum) => self.disk_probe(path, minimum)
    Tool(name, constraint) => self.tool_probe(name, constraint)
    Dns(host) => dns_probe(host)
    Tcp(host, port) => tcp_probe(host, port)
    Resource(name, minimum) => self.resource_probe(name, minimum)
  }
}

///|
pub extend Host with @doctor.Platform::{facts, read_text, inspect}
