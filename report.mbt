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
  if !remaining.is_empty() {
    out.write_char('…')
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
    ..result,
    rule_id: scrub(result.rule_id, secrets, 128),
    category: scrub(result.category, secrets, 128),
    finding: {
      ..f,
      code: scrub(f.code, secrets, 128),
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
/// A complete run has at least one result and no skipped or unsupported checks.
pub fn run_completed(results : Array[DiagnosticResult]) -> Bool {
  !results.is_empty() &&
  results
  .iter()
  .all(result => {
    let finding = result.finding
    match finding.status {
      Skipped | Unsupported => false
      _ => finding.code != "budget_exhausted"
    }
  })
}

///|
/// Rendering is deterministic when results and report metadata are supplied.
/// Known secrets are removed before truncation. Evidence keys are independently redacted.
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
  let summary = summarize(results)
  let completed = run_completed(results)
  let reason = if results.iter().any(r => r.finding.code == "cancelled") {
    "cancelled"
  } else if results.iter().any(r => r.finding.code == "budget_exhausted") {
    "budget_exhausted"
  } else if completed {
    "completed"
  } else if results.is_empty() {
    "no_checks"
  } else {
    "checks_not_executed"
  }
  let header = "total=\{results.length()} passed=\{summary.passed} warning=\{summary.warning} failed=\{summary.failed} skipped=\{summary.skipped} unsupported=\{summary.unsupported} errors=\{summary.errors} completed=\{completed} termination_reason=\{reason}"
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
        "termination_reason": Json::string(reason),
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
