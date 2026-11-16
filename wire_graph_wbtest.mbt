///|
test "portable graphs preserve Unicode actor names, rates, delays and limits" {
  let d = Draft::new()
  ignore(d.actor("采样", phases=3))
  ignore(d.actor("合并"))
  ignore(d.channel(0, 1, [1, 0, 1], [2], initial=1, capacity=7))
  let g = d.freeze()
  let bytes = g.encode()
  let decoded = decode_graph(bytes[:])
  assert_eq(decoded.actor_name(0), Some("采样"))
  assert_eq(decoded.rates(0), Some(([1, 0, 1], [2])))
  assert_eq(
    decoded.channel_info(0),
    Some({ source: 0, target: 1, initial: 1, capacity: 7, }),
  )
  assert_eq(decoded.encode(), bytes)
  for i in 0..<bytes.length() {
    assert_true(
      try {
        ignore(decode_graph(bytes[:i]))
        false
      } catch {
        _ => true
      },
    )
  }
}

///|
test "invalid UTF-8 and oversized graph headers fail before model allocation" {
  for bytes in [b"MRG\x01\x01\x00\x01\xff\x01", b"MRG\x01\x80\x80\x01\x00"] {
    assert_true(
      try {
        ignore(decode_graph(bytes[:]))
        false
      } catch {
        InvalidWire => true
        _ => false
      },
    )
  }
}

///|
test "a leading Unicode byte-order mark inside an actor name is data" {
  let d = Draft::new()
  let name = "\u{feff}signal"
  ignore(d.actor(name))
  let bytes = d.freeze().encode()
  assert_eq(decode_graph(bytes[:]).actor_name(0), Some(name))
}
