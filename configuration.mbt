///|
pub(all) enum FieldType {
  Text
  Number
  Boolean
  Object
  Array
}

///|
pub(all) struct Field {
  path : Array[String]
  kind : FieldType
  required : Bool
  allowed : Array[String]
}

///|
pub fn field(
  path : Array[String],
  kind : FieldType,
  required~ : Bool = true,
  allowed~ : Array[String] = [],
) -> Field {
  { path, kind, required, allowed, }
}

///|
fn json_at(value : Json, path : Array[String]) -> Json? {
  let mut current = value
  for key in path {
    match current {
      Object(map) =>
        match map.get(key) {
          Some(next) => current = next
          None => return None
        }
      _ => return None
    }
  }
  Some(current)
}

///|
pub fn validate_configuration(text : String, fields : Array[Field]) -> Finding {
  validate_input(text) catch {
    _ =>
      return finding(
        Error,
        "config_limit",
        "Configuration exceeds input limits",
      )
  }
  if fields.length() > 256 {
    return finding(Error, "config_limit", "Too many field constraints")
  }
  let value = @json.parse(text) catch {
    _ =>
      return finding(
        Failed,
        "config_parse",
        "Configuration is not valid JSON",
        remediation="Correct JSON syntax without including secrets in logs",
      )
  }
  if !(value is Object(_)) {
    return finding(
      Failed,
      "config_root",
      "Configuration root must be an object",
    )
  }
  for field in fields {
    if field.path.is_empty() || field.path.length() > 16 {
      return finding(Error, "config_schema", "Invalid field path")
    }
    match json_at(value, field.path) {
      None =>
        if field.required {
          return finding(
            Failed,
            "config_required",
            "A required configuration field is missing",
            remediation="Consult the project's configuration schema",
          )
        }
      Some(item) => {
        let valid = match (field.kind, item) {
          (Text, String(_))
          | (Number, Number(_, ..))
          | (Boolean, True | False)
          | (Object, Object(_))
          | (Array, Array(_)) => true
          _ => false
        }
        if !valid {
          return finding(
            Failed,
            "config_type",
            "A configuration field has the wrong type",
          )
        }
        if !field.allowed.is_empty() {
          match item {
            String(s) =>
              if !field.allowed.contains(s) {
                return finding(
                  Failed,
                  "config_value",
                  "A configuration field has a disallowed value",
                )
              }
            _ =>
              return finding(
                Error,
                "config_schema",
                "Allowed values require a text field",
              )
          }
        }
      }
    }
  }
  finding(Passed, "config_valid", "JSON syntax and declared fields are valid")
}

///|
pub fn configuration_rule(
  id : String,
  platform : &Platform,
  path : String,
  fields : Array[Field],
) -> Rule raise DoctorError {
  if !safe_relative(path) {
    raise DoctorError("unsafe configuration path")
  }
  let schema = fields.map(f => {
    ..f,
    path: f.path.copy(),
    allowed: f.allowed.copy(),
  })
  rule(id, "configuration", _ => {
    let text = platform.read_text(path, 65536) catch {
      err => {
        if @async.is_being_cancelled() {
          raise err
        }
        return finding(
          Error,
          "config_access",
          "Cannot safely read configuration",
          remediation="Check path, size, symlinks, and read permissions",
        )
      }
    }
    validate_configuration(text, schema)
  })
}
