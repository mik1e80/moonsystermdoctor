///|
/// Version shared by the CLI and its reports.
pub let tool_version : String = "0.1.2-rc.1"

///|
pub(all) struct ReportMetadata {
  started_at_unix_ms : UInt64
  tool_version : String
  os : String
  backend : String
}

///|
pub fn report_metadata(
  started_at_unix_ms~ : UInt64 = @env.now(),
  os~ : String = "unknown",
  backend~ : String = "unknown",
) -> ReportMetadata {
  { started_at_unix_ms, tool_version, os, backend, }
}
