///|
fn dependency_source(map : Map[String, Json]) -> String raise DoctorError {
  let source = text_field(map, "source")
  if source.trim().is_empty() {
    raise DoctorError("dependency source must not be blank")
  }
  source
}

///|
fn decode_dependency(
  id : String,
  map : Map[String, Json],
  platform : &Platform,
) -> Rule raise DoctorError {
  let name = text_field(map, "package")
  let source = if map.contains("source") {
    Some(dependency_source(map))
  } else {
    None
  }
  let base = observed_dependency_rule(
    id,
    name,
    text_field(map, "constraint"),
    source,
  )
  let manifest = optional_text(map, "manifest", "")
  let digest = optional_text(map, "manifest_sha256", "").to_lower()
  if map.contains("manifest") || map.contains("manifest_sha256") {
    if !safe_relative(manifest) ||
      digest.length() != 64 ||
      !digest.iter().all(c => c.is_ascii_digit() || (c >= 'a' && c <= 'f')) {
      raise DoctorError(
        "snapshot requires a safe manifest path and SHA-256 digest",
      )
    }
  }
  if map.get("snapshot") is None {
    if manifest != "" {
      raise DoctorError("manifest verification requires a Moon tree snapshot")
    }
    return base
  }
  let path = text_field(map, "snapshot")
  if !safe_relative(path) {
    raise DoctorError("unsafe dependency snapshot path")
  }
  {
    ..base,
    execute: ctx => {
      if manifest != "" {
        let actual = @crypto.bytes_to_hex_string(
          @crypto.sha256(@utf8.encode(platform.read_text(manifest, 65536))),
        ) catch {
          err => {
            if @async.is_being_cancelled() {
              raise err
            }
            return finding(
              Error,
              "dependency_snapshot_manifest",
              "The snapshot's project manifest could not be read",
            )
          }
        }
        if actual != digest {
          return finding(
            Failed,
            "dependency_snapshot_stale",
            "The project manifest changed since this snapshot was recorded",
            remediation="Regenerate the Moon tree snapshot and record the current manifest digest",
          )
        }
      }
      let observed = read_moon_dependency(platform.read_text(path, 65536), name) catch {
        err => {
          if @async.is_being_cancelled() {
            raise err
          }
          return finding(
            Error,
            "dependency_snapshot",
            "Cannot read or validate Moon tree snapshot",
            remediation="Export a successful moon tree --json result to a root-relative file",
          )
        }
      }
      match observed {
        None =>
          finding(
            Failed,
            "dependency_missing",
            "Dependency is absent from the Moon graph's direct imports",
          )
        Some((version, kind)) => {
          let facts = ctx.facts.copy()
          facts["dependency." + name] = version
          facts["dependency_source." + name] = kind
          (base.execute)({ ..ctx, facts, })
        }
      }
    },
  }
}

///|
/// Read a direct dependency from a successful Moon module graph export.
pub fn read_moon_dependency(
  content : String,
  name : String,
) -> (String, String)? raise DoctorError {
  validate_input(content)
  let data = @json.parse(content, reject_duplicate_keys=true) catch {
    _ => raise DoctorError("invalid Moon dependency JSON")
  }
  let map = object(data)
  if int_field(map, "version", 0, 1, 1) != 1 ||
    text_field(map, "status") != "success" {
    raise DoctorError("unsupported or failed Moon dependency graph")
  }
  let modules = array(required(map, "modules"))
  if modules.is_empty() {
    raise DoctorError("missing Moon graph modules")
  }
  let root = int_field(map, "root", -1, 0, modules.length() - 1)
  if root < 0 {
    raise DoctorError("missing Moon graph root")
  }
  let mut seen : (String, String)? = None
  for value in array(required(map, "edges")) {
    let edge = object(value)
    let from = int_field(edge, "from", -1, 0, modules.length() - 1)
    if from < 0 {
      raise DoctorError("missing Moon edge origin")
    }
    if from == root && text_field(edge, "name") == name {
      let to = int_field(edge, "to", -1, 0, modules.length() - 1)
      if to == root {
        raise DoctorError("Moon graph root cannot import itself")
      }
      if to < 0 {
        raise DoctorError("missing Moon edge target")
      }
      let module_ = object(modules[to])
      if text_field(module_, "name") != name {
        raise DoctorError("Moon edge name differs from its target")
      }
      let version = text_field(module_, "version")
      Version::parse(version) |> ignore
      let source = text_field(object(required(module_, "source")), "kind")
      if source.trim().is_empty() {
        raise DoctorError("missing dependency source kind")
      }
      if seen is Some(previous) && previous != (version, source) {
        raise DoctorError("conflicting resolved dependencies")
      }
      seen = Some((version, source))
    }
  }
  seen
}
