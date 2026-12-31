///|
async test "network probes are opt-in and TCP reaches a loopback listener" {
  let host = @native.Host::new(".")
  let registry = @doctor.Registry::new()
  registry.register(
    @doctor.platform_check("network.dns", "network", host, Dns("localhost")),
  )
  let disabled = registry.run(@doctor.context())
  assert_eq(disabled[0].finding.code, "network_disabled")
  let enabled = registry.run(@doctor.context(allow_network=true))
  assert_eq(enabled[0].finding.code, "dns_resolved")
  let server = @socket.TcpServer(@socket.Addr::parse("127.0.0.1:0"))
  defer server.close()
  let tcp = @doctor.Registry::new()
  tcp.register(
    @doctor.platform_check(
      "loopback",
      "network",
      host,
      Tcp("127.0.0.1", server.addr.port()),
    ),
  )
  assert_eq(tcp.run(@doctor.context())[0].finding.code, "network_disabled")
  let result = @async.with_timeout(2000, () => {
    tcp.run(@doctor.context(allow_network=true))[0].finding
  })
  assert_eq(result.code, "tcp_connected")
  assert_eq(host.inspect(Tcp("localhost", 0)).code, "network_target")
  for
    target in [
      "999.0.0.1", "bad..name", "-host.example", "0:bad:::", "example.com:80",
    ] {
    assert_eq(host.inspect(Tcp(target, 80)).code, "network_target")
  }
}

///|
async test "TCP hostname tries both IPv4 and IPv6 addresses" {
  let host = @native.Host::new(".")
  // Test each loopback family separately: whichever address is preferred
  // by the resolver, the listener in the other family must also succeed.
  let ipv4 = @socket.TcpServer(@socket.Addr::parse("127.0.0.1:0"))
  defer ipv4.close()
  let ipv6 = @socket.TcpServer(@socket.Addr::parse("[::1]:0"), dual_stack=false)
  defer ipv6.close()
  let registry = @doctor.Registry::new()
  for (name, port) in [("v4", ipv4.addr.port()), ("v6", ipv6.addr.port())] {
    registry.register(
      @doctor.platform_check(name, "network", host, Tcp("localhost", port)),
    )
  }
  let disabled = registry.run(@doctor.context())
  assert_true(disabled.iter().all(r => r.finding.code == "network_disabled"))
  let enabled = registry.run(@doctor.context(allow_network=true), jobs=2)
  assert_eq(enabled.length(), 2)
  assert_true(enabled.iter().all(r => r.finding.code == "tcp_connected"))
}
