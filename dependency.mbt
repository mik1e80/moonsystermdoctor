///|
/// Installed versions are supplied as facts named `dependency.<name>`.
/// This checks observations; it does not resolve or install packages.
pub fn dependency_rule(
  id : String,
  name : String,
  constraint : String,
) -> Rule raise DoctorError {
  if name.is_empty() || name.length() > 256 {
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
        let version = Version::parse(text) catch {
          _ =>
            return finding(
              Error,
              "dependency_invalid_version",
              "Observed dependency version is not valid SemVer",
            )
        }
        if requirement.accepts(version) {
          finding(
            Passed,
            "dependency_satisfied",
            "Observed dependency satisfies its requirement",
          )
        } else {
          finding(
            Failed,
            "dependency_mismatch",
            "Observed dependency version is outside the requirement",
            remediation="Use the package manager to reconcile the installed version",
          )
        }
      }
    }
  })
}
