///|
fn valid_hostname(host : String) -> Bool {
  if host.is_empty() || host.length() > 254 {
    return false
  }
  if host.contains(":") {
    return @socket.Addr::parse("[\{host}]:0").is_ipv6() catch { _ => false }
  }
  if host.contains(".") && host.iter().all(c => c == '.' || c.is_ascii_digit()) {
    return try @socket.Addr::parse("\{host}:0").is_ipv6() == false catch {
      _ => false
    }
  }
  let name = host[:].strip_suffix(".").unwrap_or(host[:])
  name.length() <= 253 &&
  name
  .split(".")
  .all(label => {
    !label.is_empty() &&
    label.length() <= 63 &&
    !label.has_prefix("-") &&
    !label.has_suffix("-") &&
    label
    .iter()
    .all(c => c.is_ascii_alphabetic() || c.is_ascii_digit() || c == '-')
  })
}

///|
async fn dns_probe(host : String) -> @doctor.Finding {
  if !valid_hostname(host) {
    return @doctor.finding(Error, "network_target", "Invalid DNS target")
  }
  try {
    @socket.Addr::resolve(host, port=0) |> ignore
    @doctor.finding(Passed, "dns_resolved", "DNS target resolved successfully")
  } catch {
    err => {
      if @async.is_being_cancelled() {
        raise err
      }
      @doctor.finding(
        Failed,
        "dns_failure",
        "DNS resolution failed",
        remediation="Check the hostname and configured resolver",
      )
    }
  }
}

///|
async fn tcp_probe(host : String, port : Int32) -> @doctor.Finding {
  if !valid_hostname(host) || port < 1 || port > 65535 {
    return @doctor.finding(Error, "network_target", "Invalid TCP target")
  }
  let address = @socket.Addr::resolve(host, port~) catch {
    err => {
      if @async.is_being_cancelled() {
        raise err
      }
      return @doctor.finding(
        Failed,
        "dns_failure",
        "TCP target could not be resolved",
      )
    }
  }
  try {
    let connection = @socket.Tcp::connect(address)
    defer connection.close()
    @doctor.finding(
      Passed,
      "tcp_connected",
      "TCP handshake succeeded; application health was not tested",
    )
  } catch {
    err => {
      if @async.is_being_cancelled() {
        raise err
      }
      let reason = match err {
        @os_error.OSError(_) as error if error.is_ECONNREFUSED() =>
          "connection_refused"
        _ => "connection_error"
      }
      @doctor.finding(
        Failed,
        "tcp_failure",
        "TCP connection failed",
        evidence=[{ key: "reason", value: reason, sensitive: false, }],
        remediation="Check target service, port and firewall",
      )
    }
  }
}
