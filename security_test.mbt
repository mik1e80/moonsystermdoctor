///|
test "portable paths deny traversal absolute drives alternate streams and controls" {
  for
    path in [
      "../secret", "a/../../x", "C:\\secret", "//server/share", "a\\..\\b", "file:stream",
      "a/", "a\u0000b", "a/../b", "a./b", "sub/NUL.txt", "aux .json", "sub/COM¹",
      "LPT1.txt", "a?/b",
    ] {
    assert_false(@moonsystemdoctor.safe_relative(path), msg=path)
  }
  assert_true(@moonsystemdoctor.safe_relative("config/doctor.json"))
  assert_true(
    try {
      @moonsystemdoctor.validate_input("[[[0]]]", max_depth=2)
      false
    } catch {
      _ => true
    },
  )
  @moonsystemdoctor.validate_input("{\"text\":\"[[[\"}", max_depth=1)
  assert_true(@moonsystemdoctor.sensitive_key("MY_API_TOKEN"))
  for
    key in [
      "AWS_ACCESS_KEY_ID", "DATABASE_URL", "DB_PASS", "SSH_KEY", "APIKEY", "X-Api-Key",
      "privateKey", "aws.accessKeyId",
    ] {
    assert_true(@moonsystemdoctor.sensitive_key(key))
  }
  assert_false(
    @moonsystemdoctor.display_text("hello\u001b[31m").contains("\u001b"),
  )
}

///|
async test "mock unsupported remains unsupported and network defaults to skipped" {
  let mock : &@moonsystemdoctor.Platform = @moonsystemdoctor.MockPlatform::new()
  let registry = @moonsystemdoctor.Registry::new()
  registry.register(
    @moonsystemdoctor.platform_check(
      "file",
      "filesystem",
      mock,
      File("missing", Exists),
    ),
  )
  registry.register(
    @moonsystemdoctor.platform_check(
      "dns",
      "network",
      mock,
      Dns("example.invalid"),
    ),
  )
  let results = registry.run(@moonsystemdoctor.context())
  assert_eq(@moonsystemdoctor.summarize(results).unsupported, 1)
  assert_eq(@moonsystemdoctor.summarize(results).skipped, 1)
}
