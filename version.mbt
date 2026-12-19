///|
pub struct Version {
  major : Int32
  minor : Int32
  patch : Int32
  prerelease : Array[String]
}

///|
fn numeric(value : String) -> Bool {
  !value.is_empty() && value.iter().all(c => c.is_ascii_digit())
}

///|
fn component(value : String) -> Int32 raise DoctorError {
  if !numeric(value) || (value.length() > 1 && value.has_prefix("0")) {
    raise DoctorError("invalid version component")
  }
  @string.parse_int(value) catch {
    _ => raise DoctorError("version component out of range")
  }
}

///|
fn identifiers(
  value : String,
  prerelease : Bool,
) -> Array[String] raise DoctorError {
  let parts = value.split(".").map(v => v.to_owned()).collect()
  for part in parts {
    if part.is_empty() ||
      !part
      .iter()
      .all(c => c.is_ascii_alphabetic() || c.is_ascii_digit() || c == '-') {
      raise DoctorError("invalid version identifier")
    }
    if prerelease && numeric(part) && part.length() > 1 && part.has_prefix("0") {
      raise DoctorError("leading zero in prerelease")
    }
  }
  parts
}

///|
pub fn Version::parse(text : String) -> Version raise DoctorError {
  if text.length() > 128 {
    raise DoctorError("version is too long")
  }
  let body = match text.split_once("+") {
    Some((base, build)) => {
      identifiers(build.to_owned(), false) |> ignore
      base.to_owned()
    }
    None => text
  }
  let (base, pre) = match body.split_once("-") {
    Some((base, pre)) => (base.to_owned(), identifiers(pre.to_owned(), true))
    None => (body, [])
  }
  let fields = base.split(".").map(v => v.to_owned()).collect()
  if fields.length() != 3 {
    raise DoctorError("expected major.minor.patch")
  }
  {
    major: component(fields[0]),
    minor: component(fields[1]),
    patch: component(fields[2]),
    prerelease: pre,
  }
}

///|
fn lexical(a : String, b : String) -> Int32 {
  let aa = a.iter().collect()
  let bb = b.iter().collect()
  let length = if aa.length() < bb.length() { aa.length() } else { bb.length() }
  for i in 0..<length {
    if aa[i] < bb[i] {
      return -1
    }
    if aa[i] > bb[i] {
      return 1
    }
  }
  aa.length().compare(bb.length())
}

///|
pub fn Version::compare(self : Version, other : Version) -> Int32 {
  for
    pair in [
      (self.major, other.major),
      (self.minor, other.minor),
      (self.patch, other.patch),
    ] {
    let cmp = pair.0.compare(pair.1)
    if cmp != 0 {
      return cmp
    }
  }
  if self.prerelease.is_empty() {
    return if other.prerelease.is_empty() { 0 } else { 1 }
  }
  if other.prerelease.is_empty() {
    return -1
  }
  let length = if self.prerelease.length() < other.prerelease.length() {
    self.prerelease.length()
  } else {
    other.prerelease.length()
  }
  for i in 0..<length {
    let a = self.prerelease[i]
    let b = other.prerelease[i]
    let an = numeric(a)
    let bn = numeric(b)
    let cmp = if an && bn {
      let len = a.length().compare(b.length())
      if len == 0 {
        lexical(a, b)
      } else {
        len
      }
    } else if an {
      -1
    } else if bn {
      1
    } else {
      lexical(a, b)
    }
    if cmp != 0 {
      return cmp
    }
  }
  self.prerelease.length().compare(other.prerelease.length())
}

///|
pub struct Requirement {
  lower : (Version, Bool)?
  upper : (Version, Bool)?
  prerelease_cores : Array[(Int32, Int32, Int32)]
}

///|
fn Version::next_major(self : Version) -> Version? {
  if self.major == 2147483647 {
    None
  } else {
    Some({ major: self.major + 1, minor: 0, patch: 0, prerelease: [], })
  }
}

///|
fn Version::next_minor(self : Version) -> Version? {
  if self.minor == 2147483647 {
    self.next_major()
  } else {
    Some({ ..self, minor: self.minor + 1, patch: 0, prerelease: [], })
  }
}

///|
fn Version::next_patch(self : Version) -> Version? {
  if self.patch == 2147483647 {
    self.next_minor()
  } else {
    Some({ ..self, patch: self.patch + 1, prerelease: [], })
  }
}

///|
fn tighten_lower(
  current : (Version, Bool)?,
  bound : (Version, Bool),
) -> (Version, Bool)? {
  match current {
    None => Some(bound)
    Some(old) => {
      let c = old.0.compare(bound.0)
      if c < 0 {
        Some(bound)
      } else if c == 0 {
        Some((old.0, old.1 && bound.1))
      } else {
        current
      }
    }
  }
}

///|
fn tighten_upper(
  current : (Version, Bool)?,
  bound : (Version, Bool),
) -> (Version, Bool)? {
  match current {
    None => Some(bound)
    Some(old) => {
      let c = old.0.compare(bound.0)
      if c > 0 {
        Some(bound)
      } else if c == 0 {
        Some((old.0, old.1 && bound.1))
      } else {
        current
      }
    }
  }
}

///|
pub fn Requirement::parse(text : String) -> Requirement raise DoctorError {
  if text.is_empty() || text.length() > 512 {
    raise DoctorError("invalid requirement length")
  }
  let mut lower = None
  let mut upper = None
  let cores = []
  let terms = text
    .replace_all(old=",", new=" ")
    .split(" ")
    .filter(s => !s.is_empty())
    .collect()
  if terms.is_empty() {
    raise DoctorError("empty requirement")
  }
  for term in terms {
    if term == "*" {
      continue
    }
    let raw = term.to_owned()
    let op = if raw.has_prefix(">=") {
      ">="
    } else if raw.has_prefix("<=") {
      "<="
    } else if raw.has_prefix(">") {
      ">"
    } else if raw.has_prefix("<") {
      "<"
    } else if raw.has_prefix("=") {
      "="
    } else if raw.has_prefix("^") {
      "^"
    } else if raw.has_prefix("~") {
      "~"
    } else {
      ""
    }
    let v = Version::parse(raw[op.length():].to_owned())
    if !v.prerelease.is_empty() {
      cores.push((v.major, v.minor, v.patch))
    }
    match op {
      ">=" | ">" => lower = tighten_lower(lower, (v, op == ">="))
      "<=" | "<" => upper = tighten_upper(upper, (v, op == "<="))
      "^" | "~" => {
        lower = tighten_lower(lower, (v, true))
        let next = if op == "~" {
          v.next_minor()
        } else if v.major > 0 {
          v.next_major()
        } else if v.minor > 0 {
          v.next_minor()
        } else {
          v.next_patch()
        }
        if next is Some(bound) {
          upper = tighten_upper(upper, (bound, false))
        }
      }
      _ => {
        lower = tighten_lower(lower, (v, true))
        upper = tighten_upper(upper, (v, true))
      }
    }
  }
  { lower, upper, prerelease_cores: cores, }
}

///|
pub fn Requirement::conflicts(self : Requirement) -> Bool {
  let first = match self.lower {
    None => Some({ major: 0, minor: 0, patch: 0, prerelease: [], })
    Some((v, inclusive)) =>
      if inclusive || !v.prerelease.is_empty() {
        Some({ ..v, prerelease: [], })
      } else {
        v.next_patch()
      }
  }
  if first is Some(version) && self.accepts(version) {
    return false
  }
  for core in self.prerelease_cores {
    // A prerelease core starts at "-0". Appending ".0" gives the first
    // identifier sequence strictly above an exclusive prerelease bound.
    let prerelease = match self.lower {
      Some((v, inclusive)) if (v.major, v.minor, v.patch) == core &&
        !v.prerelease.is_empty() =>
        if inclusive {
          v.prerelease
        } else {
          v.prerelease + ["0"]
        }
      _ => ["0"]
    }
    if self.accepts({ major: core.0, minor: core.1, patch: core.2, prerelease, }) {
      return false
    }
  }
  true
}

///|
pub fn Requirement::accepts(self : Requirement, version : Version) -> Bool {
  if self.lower is None && self.upper is None {
    return true
  }
  if !version.prerelease.is_empty() &&
    !self.prerelease_cores.contains(
      (version.major, version.minor, version.patch),
    ) {
    return false
  }
  let lo = match self.lower {
    None => true
    Some((v, inclusive)) => {
      let c = version.compare(v)
      c > 0 || (c == 0 && inclusive)
    }
  }
  let hi = match self.upper {
    None => true
    Some((v, inclusive)) => {
      let c = version.compare(v)
      c < 0 || (c == 0 && inclusive)
    }
  }
  lo && hi
}
