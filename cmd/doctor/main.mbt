///|
extern "c" fn exit(code : Int32) -> Unit = "exit"

///|
async fn run() -> Int32 {
  let options = @cli.parse(@env.args()[1:].to_owned())
  match options.command {
    Help => {
      println(@cli.help())
      return 0
    }
    Version => {
      println("MoonSystemDoctor " + @core.tool_version)
      return 0
    }
    _ => ()
  }
  let host = match options.trusted_tools {
    Some(dir) => @native.Host::with_trusted_tools(options.root, [dir])
    None => @native.Host::new(options.root)
  }
  if options.comparison is Some((before, after)) {
    let changes = @cli.compare_reports(
      host.read(before, limit=1048576),
      host.read(after, limit=1048576),
    )
    println(changes)
    return if changes == "[]" { 0 } else { 1 }
  }
  let config = match options.config {
    None => @core.default_configuration(host)
    Some(path) => @core.Configuration::parse(host.read(path), host)
  }
  if options.command is Rules {
    let secrets = @core.secret_values(host.facts())
    for rule in config.registry.list() {
      let name = @core.redact_message(rule.name, secrets)
      println("\{rule.id}\t\{rule.category}\tenabled=\{rule.enabled}\t\{name}")
    }
    return 0
  }
  let selected = config.selection(
    profile?=options.profile,
    category?=options.category,
  )
  let ctx = config.context(host, allow_network=options.allow_network)
  let metadata = @core.report_metadata(
    os=ctx.facts.get("doctor.os").unwrap_or("unknown"),
    backend="native",
  )
  let results = config.registry.run(
    ctx,
    selected~,
    budget_ms=options.budget_ms,
    jobs=options.jobs,
  )
  println(
    @core.render_report(
      results,
      options.format,
      secrets=@core.secret_values(ctx.facts),
      metadata~,
    ),
  )
  let code = @core.summarize(results).exit_code(strict=options.strict)
  if code == 0 && options.require_complete && !@core.run_completed(results) {
    1
  } else {
    code
  }
}

///|
async fn main {
  let code = run() catch {
    @core.DoctorError(reason) => {
      let secrets = @core.secret_values(@env.get_env_vars())
      @stdio.stderr.write(
        "doctor: " + @core.redact_message(reason, secrets) + "\n",
      )
      2
    }
    err => {
      if @async.is_being_cancelled() {
        raise err
      }
      @stdio.stderr.write(
        "doctor: host operation failed; check root, permissions and platform capabilities\n",
      )
      2
    }
  }
  exit(code)
}
