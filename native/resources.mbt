///|
extern "c" fn architecture() -> Int32 = "msd_architecture"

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
    "disk_available_bytes" => disk_available(@utf8.encode(self.root))
    _ =>
      return @doctor.finding(
        Unsupported,
        "resource_unsupported",
        "Unknown resource metric",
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
