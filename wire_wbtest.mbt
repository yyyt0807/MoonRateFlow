///|
test "wire roundtrip retains checked capacity limits and canonical runs" {
  let d = Draft::new()
  ignore(d.actor("batch"))
  ignore(d.actor("consume"))
  ignore(d.sdf(0, 1, 3, 1, capacity=250))
  let g = d.freeze()
  let p = g.verify_with_limits([0, 1, 1, 1], [3])
  let raw = p.encode()
  let recovered = g.decode_plan(raw[:])
  assert_eq(recovered.order(), p.order())
  assert_eq(recovered.capacities(), [3])
  assert_eq(recovered.encode(), raw)
  for i in 0..<raw.length() {
    assert_true(
      try {
        ignore(g.decode_plan(raw[:i]))
        false
      } catch {
        _ => true
      },
    )
  }
  let bad = raw + b"\x00"
  assert_true(
    try {
      ignore(g.decode_plan(bad[:]))
      false
    } catch {
      InvalidWire => true
      _ => false
    },
  )
}

///|
test "nonminimal varints are rejected at the format boundary" {
  let g = Draft::new().freeze()
  let bytes = b"MRF\x01\x80\x00\x00\x00"
  assert_true(
    try {
      ignore(g.decode_plan(bytes[:]))
      false
    } catch {
      InvalidWire => true
      _ => false
    },
  )
}
