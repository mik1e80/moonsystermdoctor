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
  let host = @native.Host::new(options.root)
  let config = match options.config {
    None => @core.default_configuration(host)
    Some(path) => @core.Configuration::parse(host.read(path), host)
  }
  if options.command is Rules {
    for rule in config.registry.list() {
      println(
        @core.display_text(
          "\{rule.id}\t\{rule.category}\tenabled=\{rule.enabled}\t\{rule.name}",
        ),
      )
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
  @core.summarize(results).exit_code(strict=options.strict)
}

///|
async fn main {
  let code = run() catch {
    @core.DoctorError(reason) => {
      @stdio.stderr.write("doctor: " + @core.display_text(reason) + "\n")
      2
    }
    _ => {
      @stdio.stderr.write(
        "doctor: host operation failed; check root, permissions and platform capabilities\n",
      )
      2
    }
  }
  exit(code)
}
