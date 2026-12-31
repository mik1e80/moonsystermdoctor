///|
/// Installed versions are supplied as facts named `dependency.<name>`.
/// This checks observations; it does not resolve or install packages.
pub fn dependency_rule(
  id : String,
  name : String,
  constraint : String,
) -> Rule raise DoctorError {
  observed_dependency_rule(id, name, constraint, None)
}

///|
fn observed_dependency_rule(
  id : String,
  name : String,
  constraint : String,
  source : String?,
) -> Rule raise DoctorError {
  if name.trim().is_empty() || name.length() > 256 {
    raise DoctorError("invalid dependency name")
  }
  let requirement = Requirement::parse(constraint)
  rule(id, "dependency", ctx => {
    if requirement.conflicts() {
      return finding(
        Failed,
        "dependency_conflict",
        "Version constraints cannot be satisfied",
        remediation="Reconcile the project's version requirements",
      )
    }
    match ctx.facts.get("dependency." + name) {
      None =>
        finding(
          Failed,
          "dependency_missing",
          "No installed dependency observation was supplied",
          remediation="Inspect the package manager's dependency inventory",
        )
      Some(text) => {
        if source is Some(_) && !ctx.facts.contains("dependency_source." + name) {
          return finding(
            Failed,
            "dependency_source_missing",
            "No source was recorded for this dependency",
            remediation="Supply both version and source in inventory, or export a Moon tree snapshot",
          )
        }
        if source is Some(expected) &&
          ctx.facts.get("dependency_source." + name) != Some(expected) {
          return finding(
            Failed,
            "dependency_source",
            "Dependency source differs from the expected source",
            remediation="Check the declared source against the inventory or Moon tree snapshot",
          )
        }
        let version = Version::parse(text) catch {
          _ =>
            return finding(
              Error,
              "dependency_invalid_version",
              "Observed dependency version is not valid SemVer",
            )
        }
        // Build metadata does not affect precedence and may contain private identifiers.
        let observed = text
          .split_once("+")
          .map(parts => parts.0.to_owned())
          .unwrap_or(text)
        let evidence : Array[Evidence] = [
          { key: "observed_version", value: observed, sensitive: false, },
        ]
        if requirement.accepts(version) {
          finding(
            Passed,
            "dependency_satisfied",
            "Observed dependency satisfies its requirement",
            evidence~,
          )
        } else {
          finding(
            Failed,
            "dependency_mismatch",
            "Observed dependency version is outside the requirement",
            evidence~,
            remediation="Use the package manager to reconcile the installed version",
          )
        }
      }
    }
  })
}
