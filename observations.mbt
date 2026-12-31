///|
/// Convert only known failures into public diagnostics. Never echo a path or OS error.
fn read_failure(err : Error, fallback : String) -> Finding {
  let (code, tip) = match err {
    DoctorError("file is missing" | "mock file is absent") =>
      (
        "file_missing", "Check the root-relative filename and generate missing inputs",
      )
    DoctorError("file exceeds size limit") =>
      ("file_too_large", "Reduce the input to at most 65536 bytes")
    DoctorError("invalid UTF-8 file") =>
      ("file_invalid_encoding", "Save the input as UTF-8")
    DoctorError(
      "symbolic links are not allowed"
      | "reparse points are not allowed",
    ) =>
      (
        "file_link_denied", "Use a regular file without links under the diagnostic root",
      )
    DoctorError("access denied") =>
      ("file_permission", "Check read permissions for this account")
    DoctorError("special files are not allowed") =>
      ("path_kind", "Use a regular file")
    _ => (fallback, "Check the diagnostic root, permissions and file type")
  }
  finding(
    Error,
    code,
    "Cannot safely read the requested input",
    remediation=tip,
  )
}

///|
/// Accept JSON manifests or literal name/version lines in a Moon module header.
/// Do not run a package manager or interpret expressions.
fn installed_version(
  text : String,
  expected : String,
) -> String raise DoctorError {
  validate_input(text)
  let fields : Map[String, Json] = if text.trim().has_prefix("{") {
    object(
      @json.parse(text, reject_duplicate_keys=true) catch {
        _ => raise DoctorError("invalid manifest")
      },
    )
  } else {
    let header = Map([])
    for raw in text.split("\n") {
      let line = raw.trim()
      if line.is_empty() || line.has_prefix("//") {
        continue
      }
      if line.has_prefix("import ") || line.has_prefix("import{") {
        break
      }
      guard line.split_once("=") is Some((lhs, rhs)) else {
        if header.length() == 2 {
          break
        }
        raise DoctorError("unsupported module header")
      }
      let key = lhs.trim().to_owned()
      if key != "name" && key != "version" {
        continue
      }
      if header.contains(key) {
        raise DoctorError("duplicate module field")
      }
      header[key] = @json.parse(rhs.trim().to_owned()) catch {
        _ => raise DoctorError("invalid module field")
      }
    }
    header
  }
  if text_field(fields, "name") != expected {
    raise DoctorError("module name mismatch")
  }
  let version = text_field(fields, "version")
  ignore(Version::parse(version))
  version
}

///|
fn module_file_rule(
  base : Rule,
  platform : &Platform,
  path : String,
  name : String,
) -> Rule {
  {
    ..base,
    execute: ctx => {
      let text = platform.read_text(path, 65536) catch {
        err => {
          if @async.is_being_cancelled() {
            raise err
          }
          return read_failure(err, "dependency_module_unreadable")
        }
      }
      let version = installed_version(text, name) catch {
        _ =>
          return finding(
            Error,
            "dependency_module_invalid",
            "Invalid or mismatched module metadata",
            remediation="Check module name and literal SemVer version in moon.mod or moon.mod.json",
          )
      }
      let facts = ctx.facts.copy()
      facts["dependency." + name] = version
      facts["dependency_source." + name] = "module_file"
      (base.execute)({ ..ctx, facts, })
    },
  }
}
