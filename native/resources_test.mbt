///|
async test "native counters return actual CPU memory disk observations" {
  let host = @native.Host::new(".")
  assert_false(host.facts().get("doctor.arch").unwrap() == "unknown")
  for metric in ["cpu_count", "memory_available_bytes", "disk_available_bytes"] {
    let result = host.inspect(Resource(metric, 0L))
    assert_eq(result.status.label(), "passed")
    assert_eq(result.evidence.length(), 1)
  }
  assert_eq(host.inspect(Resource("unknown", 0L)).status.label(), "unsupported")
}
