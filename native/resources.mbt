///|
extern "c" fn architecture() -> Int32 = "msd_architecture"

///|
extern "c" fn os_version() -> Bytes = "msd_os_version"

///|
extern "c" fn memory_total() -> Int64 = "msd_memory_total"

///|
extern "c" fn process_id() -> Int64 = "msd_process_id"

///|
extern "c" fn cpu_count() -> Int64 = "msd_cpu_count"

///|
extern "c" fn memory_available() -> Int64 = "msd_memory_available"

///|
#borrow(path)
extern "c" fn disk_available(path : Bytes) -> Int64 = "msd_disk_available"

///|
fn Host::resource_probe(
  self : Host,
  name : String,
  minimum : Int64,
) -> @doctor.Finding {
  if minimum < 0L {
    return @doctor.finding(
      Error,
      "resource_threshold",
      "Resource minimum must be nonnegative",
    )
  }
  let observed = match name {
    "cpu_count" => cpu_count()
    "memory_available_bytes" => memory_available()
    "memory_total_bytes" => memory_total()
    "process_id" => process_id()
    "disk_available_bytes" => disk_available(@utf8.encode(self.root))
    _ =>
      return @doctor.finding(
        Unsupported,
        "resource_unsupported",
        "Unknown resource metric",
      )
  }
  counter_finding(name, minimum, observed)
}

///|
async fn Host::disk_probe(
  self : Host,
  path : String,
  minimum : Int64,
) -> @doctor.Finding {
  let location = self.file_probe(path, Exists, expected=Directory)
  if location.status is Passed {
    if self.resolve(path) is Some(dir) {
      return counter_finding(
        "disk_available_bytes",
        minimum,
        disk_available(@utf8.encode(dir)),
      )
    }
    return @doctor.finding(
      Failed,
      "file_missing",
      "Required directory is absent",
    )
  }
  location
}

///|
fn counter_finding(
  name : String,
  minimum : Int64,
  observed : Int64,
) -> @doctor.Finding {
  if minimum < 0L {
    return @doctor.finding(
      Error,
      "resource_threshold",
      "Resource minimum must be nonnegative",
    )
  }
  if observed == -2L {
    return @doctor.finding(
      Error,
      "resource_permission",
      "Permission denied while reading host resource",
    )
  }
  if observed < 0L {
    return @doctor.finding(
      Unsupported,
      "resource_unavailable",
      "Host resource counter is unavailable",
    )
  }
  @doctor.finding(
    if observed >= minimum {
      Passed
    } else {
      Warning
    },
    "resource_threshold",
    "Available host resource compared with configured minimum",
    evidence=[{ key: name, value: observed.to_string(), sensitive: false, }],
    remediation=if observed < minimum {
      "Free resources or lower workload requirements"
    } else {
      ""
    },
  )
}
