///|
pub(all) enum Command {
  Check
  Compare
  Rules
  Version
  Help
}

///|
pub struct Options {
  command : Command
  root : String
  config : String?
  trusted_tools : String?
  comparison : (String, String)?
  profile : String?
  category : String?
  format : String
  allow_network : Bool
  strict : Bool
  require_complete : Bool
  budget_ms : Int32
  jobs : Int32
}

///|
pub fn help() -> String {
  let message =
    #|MoonSystemDoctor — read-only development environment diagnostics
    #|Usage:
    #|  moon-system-doctor check [options]
    #|  moon-system-doctor compare --before OLD.json --after NEW.json [--root PATH]
    #|  moon-system-doctor rules list [--root PATH] [--config FILE]
    #|  moon-system-doctor version
    #|Options:
    #|  --root PATH           diagnostic root (default: current directory)
    #|  --config FILE         root-relative doctor JSON; replaces built-in rules
    #|  --trusted-tools DIR   replace PATH with one absolute trusted tool directory
    #|  --profile NAME        declared profile (built-in: development, ci)
    #|  --category NAME       select a category, including its prerequisites
    #|  --format FORMAT       text, json or markdown
    #|  --allow-network       allow only the configured DNS/TCP targets
    #|  --strict              exit 1 for warnings, skips or unsupported checks
    #|  --require-complete    exit 1 if a check produced no diagnosis and no error
    #|  --jobs N              concurrent checks, 1..32 (default: 1)
    #|  --budget-ms N         total run budget, 1..3600000 ms (default: 120000)
    #|Exit codes: 0 healthy; 1 diagnostic issues; 2 invalid input or execution error.
  message
}

///|
/// Arguments exclude the executable name. Unknown and duplicate options are errors.
pub fn parse(args : Array[String]) -> Options raise @doctor.DoctorError {
  if args.length() > 128 || args.iter().any(a => a.length() > 4096) {
    raise @doctor.DoctorError("arguments exceed limits")
  }
  let command : Command = match args.get(0) {
    None | Some("help" | "--help" | "-h") => Help
    Some("version" | "--version") => Version
    Some("check") => Check
    Some("compare") => Compare
    Some("rules") => Rules
    _ => raise @doctor.DoctorError("unknown command; use --help")
  }
  let mut index = if command is Rules {
    if args.get(1) != Some("list") {
      raise @doctor.DoctorError("expected rules list")
    }
    2
  } else {
    1
  }
  let options : Map[String, String] = Map([])
  let flags : Map[String, Bool] = Map([])
  while index < args.length() {
    let key = args[index]
    if options.contains(key) || flags.contains(key) {
      raise @doctor.DoctorError("duplicate CLI option")
    }
    match key {
      "--allow-network" | "--strict" | "--require-complete" => {
        flags[key] = true
        index += 1
      }
      "--root"
      | "--trusted-tools"
      | "--before"
      | "--after"
      | "--config"
      | "--profile"
      | "--category"
      | "--format"
      | "--jobs"
      | "--budget-ms" => {
        let value = args
          .get(index + 1)
          .unwrap_or_else(() => {
            raise @doctor.DoctorError("missing CLI option value")
          })
        if value.is_empty() || value.has_prefix("--") {
          raise @doctor.DoctorError("invalid CLI option value")
        }
        if (key == "--jobs" || key == "--budget-ms") &&
          !value.iter().all(c => c.is_ascii_digit()) {
          raise @doctor.DoctorError("expected decimal digits")
        }
        options[key] = value
        index += 2
      }
      _ => raise @doctor.DoctorError("unknown CLI option; use --help")
    }
  }
  if (command is Help || command is Version) && args.length() > 1 {
    raise @doctor.DoctorError("this command takes no options")
  }
  if command is Rules &&
    (
      flags.length() > 0 ||
      options.keys().any(k => k != "--root" && k != "--config")
    ) {
    raise @doctor.DoctorError("rules list accepts only --root and --config")
  }
  let comparison = if command is Compare {
    guard options.get("--before") is Some(old) &&
      options.get("--after") is Some(current) &&
      @doctor.safe_relative(old) &&
      @doctor.safe_relative(current) &&
      flags.is_empty() &&
      options.keys().all(k => ["--root", "--before", "--after"].contains(k)) else {
      raise @doctor.DoctorError(
        "compare requires safe --before and --after files",
      )
    }
    Some((old, current))
  } else {
    if options.contains("--before") || options.contains("--after") {
      raise @doctor.DoctorError("report paths require compare")
    }
    None
  }
  let format = options.get("--format").unwrap_or("text")
  if !["text", "json", "markdown"].contains(format) {
    raise @doctor.DoctorError("unknown report format")
  }
  let config = options.get("--config")
  if config is Some(path) && !@doctor.safe_relative(path) {
    raise @doctor.DoctorError("config must be a safe root-relative path")
  }
  let budget_ms = match options.get("--budget-ms") {
    None => 120000
    Some(value) => {
      let n = @string.parse_int(value) catch {
        _ => raise @doctor.DoctorError("invalid run budget")
      }
      if n < 1 || n > 3600000 {
        raise @doctor.DoctorError("run budget out of range")
      }
      n
    }
  }
  let jobs = @string.parse_int(options.get("--jobs").unwrap_or("1")) catch {
    _ => raise @doctor.DoctorError("invalid concurrency limit")
  }
  if jobs < 1 || jobs > 32 {
    raise @doctor.DoctorError("concurrency limit out of range")
  }
  {
    command,
    comparison,
    trusted_tools: options.get("--trusted-tools"),
    root: options.get("--root").unwrap_or("."),
    config,
    profile: options.get("--profile"),
    category: options.get("--category"),
    format,
    allow_network: flags.contains("--allow-network"),
    strict: flags.contains("--strict"),
    require_complete: flags.contains("--require-complete"),
    budget_ms,
    jobs,
  }
}
