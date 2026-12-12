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
