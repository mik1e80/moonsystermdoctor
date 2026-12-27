///|
fn report_index(
  content : String,
) -> Map[String, (String, String)] raise @doctor.DoctorError {
  @doctor.validate_input(content, max_bytes=1048576)
  let json = @json.parse(content, reject_duplicate_keys=true) catch {
    _ => raise @doctor.DoctorError("invalid report JSON")
  }
  guard json is Object(fields) &&
    fields.get("schema_version") == Some(Json::number(1)) &&
    fields.get("results") is Some(Array(rows)) &&
    rows.length() <= 4096 else {
    raise @doctor.DoctorError("expected report schema version 1")
  }
  let index = Map([])
  for row in rows {
    guard row is Object(values) &&
      values.get("rule_id") is Some(String(id)) &&
      values.get("status") is Some(String(status)) &&
      values.get("code") is Some(String(code)) &&
      ["passed", "warning", "failed", "unsupported", "skipped", "error"].contains(
        status,
      ) &&
      !id.is_empty() &&
      !code.is_empty() &&
      id.length() <= 256 &&
      code.length() <= 256 &&
      !index.contains(id) else {
      raise @doctor.DoctorError("invalid or duplicate report rule")
    }
    index[id] = (status, code)
  }
  index
}

///|
/// Compare public machine identifiers only. Ignore ordering, time and free text.
pub fn compare_reports(
  before : String,
  after : String,
) -> String raise @doctor.DoctorError {
  let old = report_index(before)
  let current = report_index(after)
  fn describe(value : (String, String)?) -> Json {
    match value {
      None => Json::null()
      Some((status, code)) => { "status": status, "code": code }
    }
  }
  let changes : Array[Json] = []
  for
    id in old.keys().collect() +
    current.keys().filter(id => !old.contains(id)).collect() {
    let a = old.get(id)
    let b = current.get(id)
    if a != b {
      changes.push({
        "rule_id": id,
        "before": describe(a),
        "after": describe(b),
      })
    }
  }
  Json::array(changes).stringify()
}
