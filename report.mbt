///|
/// Environment secrets are collected only for redaction, never serialized.
pub fn secret_values(facts : Map[String, String]) -> Array[String] {
  facts
  .iter()
  .filter(pair => sensitive_key(pair.0) && !pair.1.is_empty())
  .map(pair => pair.1)
  .collect()
}

///|
fn scrub(text : String, secrets : Array[String], limit : Int32) -> String {
  let out = StringBuilder()
  let mut remaining = text[:]
  let mut used = 0
  while !remaining.is_empty() && used < limit {
    let mut matched = 0
    for secret in secrets {
      if secret.length() > matched && remaining.has_prefix(secret) {
        matched = secret.length()
      }
    }
    if matched > 0 {
      let marker = "[REDACTED]"
      let count = marker.length().min(limit - used)
      out.write_string(marker[:count].to_owned())
      used += count
      remaining = remaining[matched:]
    } else {
      let c = remaining.get_char(0).unwrap()
      out.write_char(if c.is_control() { ' ' } else { c })
      used += 1
      remaining = match remaining.offset_of_nth_char(1) {
        Some(offset) => remaining[offset:]
        None => ""
      }
    }
  }
  out.to_string()
}

///|
/// Redact known values in short messages that are outside a report.
pub fn redact_message(text : String, secrets : Array[String]) -> String {
  scrub(text, secrets, 1024)
}

///|
priv struct ReportOutput {
  buffer : StringBuilder
  mut remaining : Int32
}

///|
fn ReportOutput::append(
  self : ReportOutput,
  fragment : String,
) -> Unit raise DoctorError {
  if fragment.length() > self.remaining {
    raise DoctorError("report exceeds output limit")
  }
  let bytes = @utf8.encode(fragment).length()
  if bytes > self.remaining {
    raise DoctorError("report exceeds output limit")
  }
  self.remaining -= bytes
  self.buffer.write_string(fragment)
}

///|
fn clean_result(
  result : DiagnosticResult,
  secrets : Array[String],
) -> DiagnosticResult {
  let f = result.finding
  // Extend the caller's redaction set only for this finding. Mask copies in
  // messages, guidance, and other evidence before any display truncation.
  let local_secrets = f.evidence
    .iter()
    .filter(e => !e.value.is_empty() && (e.sensitive || sensitive_key(e.key)))
    .map(e => e.value)
    .collect()
  let secrets = if local_secrets.is_empty() {
    secrets
  } else {
    secrets + local_secrets
  }
  let evidence = f.evidence
    .iter()
    .take(32)
    .map(e => Evidence::{
      key: scrub(e.key, secrets, 128),
      value: if e.sensitive || sensitive_key(e.key) {
        "[REDACTED]"
      } else {
        scrub(e.value, secrets, 512)
      },
      sensitive: e.sensitive,
    })
    .collect()
  {
    duration_ms: result.duration_ms.max(0L),
    severity: result.severity,
    rule_id: display_text(result.rule_id, limit=128),
    category: display_text(result.category, limit=128),
    finding: {
      ..f,
      code: display_text(f.code, limit=128),
      message: scrub(f.message, secrets, 1024),
      remediation: scrub(f.remediation, secrets, 1024),
      evidence,
    },
  }
}

///|
fn result_json(result : DiagnosticResult) -> Json {
  let f = result.finding
  Json::object({
    "rule_id": Json::string(result.rule_id),
    "category": Json::string(result.category),
    "status": Json::string(f.status.label()),
    "severity": Json::string(result.severity.label()),
    "code": Json::string(f.code),
    "message": Json::string(f.message),
    "evidence": Json::array(
      f.evidence.map(e => {
        Json::object({
          "key": Json::string(e.key),
          "value": Json::string(e.value),
        })
      }),
    ),
    "remediation": Json::string(f.remediation),
    "duration_ms": Json::number(result.duration_ms.to_double()),
  })
}

///|
fn markdown_cell(value : String) -> String {
  let mut text = value.replace_all(old="&", new="&amp;")
  for
    pair in [
      ("<", "&lt;"),
      (">", "&gt;"),
      ("|", "&#124;"),
      ("`", "&#96;"),
      ("[", "&#91;"),
      ("]", "&#93;"),
      ("*", "&#42;"),
      ("_", "&#95;"),
      ("\\", "&#92;"),
    ] {
    text = text.replace_all(old=pair.0, new=pair.1)
  }
  text
}

///|
priv struct RunCoverage {
  completed_checks : Int32
  incomplete_checks : Int32
  interrupted_checks : Int32
  reason : String
}

///|
fn run_coverage(results : Array[DiagnosticResult]) -> RunCoverage {
  let mut completed_checks = 0
  let mut interrupted_checks = 0
  let mut cancelled = false
  let mut budget_exhausted = false
  let mut timed_out = false
  let mut execution_error = false
  for result in results {
    let finding = result.finding
    match (finding.status, finding.code) {
      (Passed | Warning | Failed, _) => completed_checks += 1
      (Skipped, "cancelled") => {
        cancelled = true
        interrupted_checks += 1
      }
      (Skipped, "budget_exhausted") => {
        budget_exhausted = true
        interrupted_checks += 1
      }
      (Error, "timeout") => {
        timed_out = true
        interrupted_checks += 1
      }
      (Error, _) => execution_error = true
      (Skipped | Unsupported, _) => ()
    }
  }
  let incomplete_checks = results.length() - completed_checks
  let reason = if cancelled {
    "cancelled"
  } else if budget_exhausted {
    "budget_exhausted"
  } else if timed_out {
    "rule_timeout"
  } else if execution_error {
    "execution_error"
  } else if results.is_empty() {
    "no_checks"
  } else if incomplete_checks > 0 {
    "checks_not_executed"
  } else {
    "completed"
  }
  { completed_checks, incomplete_checks, interrupted_checks, reason, }
}

///|
/// A complete run has at least one check, and every check yielded a diagnosis.
pub fn run_completed(results : Array[DiagnosticResult]) -> Bool {
  run_coverage(results).reason == "completed"
}

///|
/// Rendering is deterministic when results and report metadata are supplied.
/// Known secrets are removed before truncation. Evidence keys are independently redacted.
/// At most 256 entries per finding are accepted for redaction, 32 are displayed.
pub fn render_report(
  results : Array[DiagnosticResult],
  format : String,
  secrets~ : Array[String] = [],
  max_bytes~ : Int32 = 8388608,
  metadata~ : ReportMetadata = report_metadata(),
) -> String raise DoctorError {
  if results.length() > 4096 ||
    secrets.length() > 4096 ||
    max_bytes < 1 ||
    max_bytes > 67108864 {
    raise DoctorError("invalid report limits")
  }
  // Reject oversized inputs before scanning any evidence. Trimming before
  // redaction could expose a secret copied from an undisplayed entry.
  if results.any(r => r.finding.evidence.length() > 256) {
    raise DoctorError("report evidence exceeds 256 entries per finding")
  }
  let summary = summarize(results)
  let coverage = run_coverage(results)
  let completed = coverage.reason == "completed"
  let header = "total=\{results.length()} passed=\{summary.passed} warning=\{summary.warning} failed=\{summary.failed} skipped=\{summary.skipped} unsupported=\{summary.unsupported} errors=\{summary.errors} completed=\{completed} termination_reason=\{coverage.reason} completed_checks=\{coverage.completed_checks} incomplete_checks=\{coverage.incomplete_checks} interrupted_checks=\{coverage.interrupted_checks}"
  let version = scrub(metadata.tool_version, secrets, 128)
  let os = scrub(metadata.os, secrets, 128)
  let backend = scrub(metadata.backend, secrets, 128)
  let run_info = "Tool: MoonSystemDoctor \{version}, OS: \{os}, backend: \{backend}, started (Unix ms): \{metadata.started_at_unix_ms}"
  let output : ReportOutput = { buffer: StringBuilder(), remaining: max_bytes, }
  match format {
    "json" => {
      let prefix = Json::object({
        "schema_version": Json::number(1.0),
        "completed": Json::boolean(completed),
        "termination_reason": Json::string(coverage.reason),
        "metadata": Json::object({
          "started_at_unix_ms": Json::number(
            metadata.started_at_unix_ms.to_double(),
          ),
          "tool_version": Json::string(version),
          "os": Json::string(os),
          "backend": Json::string(backend),
        }),
        "summary": Json::object({
          "total": Json::number(results.length().to_double()),
          "passed": Json::number(summary.passed.to_double()),
          "warning": Json::number(summary.warning.to_double()),
          "failed": Json::number(summary.failed.to_double()),
          "skipped": Json::number(summary.skipped.to_double()),
          "unsupported": Json::number(summary.unsupported.to_double()),
          "errors": Json::number(summary.errors.to_double()),
          "completed_checks": Json::number(
            coverage.completed_checks.to_double(),
          ),
          "incomplete_checks": Json::number(
            coverage.incomplete_checks.to_double(),
          ),
          "interrupted_checks": Json::number(
            coverage.interrupted_checks.to_double(),
          ),
        }),
      }).stringify(indent=2)
      output.append(prefix[:prefix.length() - 2].to_owned())
      output.append(",\n  \"results\": [")
      for i, raw in results {
        output.append(if i == 0 { "\n    " } else { ",\n    " })
        let entry = result_json(clean_result(raw, secrets)).stringify(indent=2)
        output.append(entry.replace_all(old="\n", new="\n    "))
      }
      output.append(if results.is_empty() { "]\n}" } else { "\n  ]\n}" })
    }
    "text" | "markdown" => {
      if format == "markdown" {
        output.append(
          "# System Health Report\n\n" +
          markdown_cell(run_info) +
          "\n\n\{header}\n\n| Rule | Category | Status | Severity | Code | Message | Remediation | Evidence | Duration ms |\n|---|---|---|---|---|---|---|---|---|\n",
        )
      } else {
        output.append("System Health Report\n\{run_info}\n\{header}\n")
      }
      for raw in results {
        let result = clean_result(raw, secrets)
        let f = result.finding
        let evidence = f.evidence.map(e => "\{e.key}=\{e.value}").join("; ")
        if format == "markdown" {
          let cells = [
            result.rule_id,
            result.category,
            f.status.label(),
            result.severity.label(),
            f.code,
            f.message,
            f.remediation,
            evidence,
            result.duration_ms.to_string(),
          ].map(markdown_cell)
          output.append("| " + cells.join(" | ") + " |\n")
        } else {
          output.append(
            "[\{f.status.label()}] \{result.rule_id} (\{f.code}, \{result.duration_ms}ms): \{f.message}\n",
          )
          if !f.remediation.is_empty() {
            output.append("  suggestion: \{f.remediation}\n")
          }
          if !evidence.is_empty() {
            output.append("  evidence: \{evidence}\n")
          }
        }
      }
    }
    _ => raise DoctorError("format must be text, json or markdown")
  }
  output.buffer.to_string()
}
