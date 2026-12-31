///|
async test "native tool probes use fixed arguments and execute the real Moon toolchain" {
  let host = @native.Host::new(".")
  let denied = host.inspect(Tool("cmd.exe /c whoami", "*"))
  assert_eq(denied.code, "tool_denied")
  assert_eq(host.inspect(Tool("node", "*")).code, "tool_trust_required")
  let result = @async.with_timeout(5000, () => host.inspect(Tool("moon", "*")))
  assert_eq(result.code, "tool_ready")
  let compiler = @async.with_timeout(5000, () => {
    host.inspect(Tool("moonc", ">=0.10.7"))
  })
  assert_eq(compiler.code, "tool_ready")
  let mismatch = @async.with_timeout(5000, () => {
    host.inspect(Tool("moonc", ">=999.0.0"))
  })
  assert_eq(mismatch.code, "tool_version")
  assert_true(mismatch.evidence.any(e => e.key == "observed_version"))
  assert_true(
    mismatch.evidence.any(e => e.key == "requirement" && e.value == ">=999.0.0"),
  )
}
