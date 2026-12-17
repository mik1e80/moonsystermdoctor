///|
/// Native Windows snapshots contain upper-case aliases. Mock platforms can
/// supply the original spelling, so also handle mixed-case keys there.
fn lookup_fact(facts : Map[String, String], key : String) -> String? {
  if facts.get(key) is Some(value) {
    return Some(value)
  }
  if facts.get("doctor.os") == Some("windows") {
    let upper = key.to_upper()
    if facts.get(upper) is Some(value) {
      return Some(value)
    }
    let mut found = None
    for name, value in facts {
      if name.to_upper() == upper {
        if found is Some(previous) && previous != value {
          return None
        }
        found = Some(value)
      }
    }
    return found
  }
  None
}

///|
/// Check presence without putting the variable's value in a report.
pub fn environment_rule(id : String, key : String, expected? : String) -> Rule {
  rule(id, "environment", ctx => {
    match lookup_fact(ctx.facts, key) {
      None =>
        finding(
          Failed,
          "env_missing",
          "Required environment variable is absent",
          remediation="Set the required variable in the calling environment",
        )
      Some(value) =>
        if value.trim().is_empty() {
          finding(
            Failed,
            "env_empty",
            "Required environment variable is empty",
            remediation="Provide a nonempty value",
          )
        } else if expected is Some(wanted) && value != wanted {
          finding(
            Failed,
            "env_invalid",
            "Environment variable does not match the required value",
            remediation="Check the variable against the project configuration",
          )
        } else {
          finding(
            Passed,
            "env_present",
            "Required environment variable is valid",
          )
        }
    }
  })
}

///|
/// PATH entries are compared as complete entries; substring matches are rejected.
pub fn inspect_path(
  value : String,
  required : String,
  windows~ : Bool = false,
) -> Finding {
  let separator = if windows { ";" } else { ":" }
  let entries = value.split(separator).map(v => v.to_owned()).collect()
  fn normalize(value : String) -> String {
    if windows {
      value
      .trim(chars="\"")
      .to_owned()
      .replace_all(old="/", new="\\")
      .to_lower()
    } else {
      value
    }
  }
  let normalized = entries.map(normalize)
  let wanted = normalize(required)
  fn blank(s : String) -> Bool {
    if windows {
      s.trim().is_empty()
    } else {
      s.is_empty()
    }
  }
  let empty = normalized.iter().any(blank)
  if blank(wanted) || !normalized.contains(wanted) {
    return finding(
      Failed,
      "path_missing",
      "Required directory is not a PATH entry",
      evidence=if empty {
        [{ key: "warning", value: "path_empty_entry", sensitive: false, }]
      } else {
        []
      },
      remediation=if empty {
        "Add the required directory to PATH and remove empty entries"
      } else {
        "Add the required directory to PATH"
      },
    )
  }
  if empty {
    return finding(
      Warning,
      "path_empty_entry",
      "PATH has an empty entry that can search the current directory",
      remediation="Remove empty PATH entries",
    )
  }
  let seen : Map[String, Bool] = Map([])
  for entry in normalized {
    if seen.contains(entry) {
      return finding(
        Warning,
        "path_duplicate",
        "PATH contains duplicate entries",
        remediation="Remove duplicate PATH entries",
      )
    }
    seen[entry] = true
  }
  finding(Passed, "path_present", "Required directory is a complete PATH entry")
}

///|
pub fn path_rule(
  id : String,
  required : String,
  windows~ : Bool = false,
) -> Rule {
  rule(id, "environment", ctx => {
    match lookup_fact(ctx.facts, "PATH") {
      Some(value) => inspect_path(value, required, windows~)
      None => finding(Failed, "path_missing", "PATH is absent")
    }
  })
}

///|
pub fn platform_rule() -> Rule {
  rule("environment.platform", "environment", ctx => {
    let os = ctx.facts.get("doctor.os").unwrap_or("unknown")
    let arch = ctx.facts.get("doctor.arch").unwrap_or("unknown")
    finding(
      if os == "unknown" || arch == "unknown" {
        Unsupported
      } else {
        Passed
      },
      "platform_identity",
      "Host platform identity",
      evidence=[
        { key: "os", value: os, sensitive: false, },
        { key: "architecture", value: arch, sensitive: false, },
      ],
    )
  })
}
