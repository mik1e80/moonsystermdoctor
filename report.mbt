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
  let mut value = text
  for secret in secrets {
    if !secret.is_empty() {
      value = value.replace_all(old=secret, new="[REDACTED]")
    }
  }
  display_text(value, limit~)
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
  let cleaned = results.map(r => clean_result(r, secrets))
  let summary = summarize(cleaned)
  let header = "total=\{results.length()} passed=\{summary.passed} warning=\{summary.warning} failed=\{summary.failed} skipped=\{summary.skipped} unsupported=\{summary.unsupported} errors=\{summary.errors}"
  let version = scrub(metadata.tool_version, secrets, 128)
  let os = scrub(metadata.os, secrets, 128)
  let backend = scrub(metadata.backend, secrets, 128)
  let run_info = "Tool: MoonSystemDoctor \{version}, OS: \{os}, backend: \{backend}, started (Unix ms): \{metadata.started_at_unix_ms}"
  let text = match format {
    "json" =>
      Json::object({
        "schema_version": Json::number(1.0),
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
        "results": Json::array(cleaned.map(result_json)),
      }).stringify(indent=2)
    "text" | "markdown" => {
      let output = StringBuilder()
      if format == "markdown" {
        output.write_string(
          "# System Health Report\n\n" +
          markdown_cell(run_info) +
          "\n\n\{header}\n\n| Rule | Category | Status | Severity | Code | Message | Remediation | Evidence | Duration ms |\n|---|---|---|---|---|---|---|---|---|\n",
        )
      } else {
        output.write_string("System Health Report\n\{run_info}\n\{header}\n")
      }
      for result in cleaned {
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
          output.write_string("| " + cells.join(" | ") + " |\n")
        } else {
          output.write_string(
            "[\{f.status.label()}] \{result.rule_id} (\{f.code}, \{result.duration_ms}ms): \{f.message}\n",
          )
          if !f.remediation.is_empty() {
            output.write_string("  suggestion: \{f.remediation}\n")
          }
          if !evidence.is_empty() {
            output.write_string("  evidence: \{evidence}\n")
          }
        }
      }
      output.to_string()
    }
    _ => raise DoctorError("format must be text, json or markdown")
  }
  if text.length() > max_bytes || @utf8.encode(text).length() > max_bytes {
    raise DoctorError("report exceeds output limit")
  }
  text
}
