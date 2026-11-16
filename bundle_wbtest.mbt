///|
test "bundled graph and proof can be installed without the original builder" {
  let d = Draft::new()
  ignore(d.actor("frame", phases=2))
  ignore(d.actor("sink"))
  ignore(d.channel(0, 1, [1, 1], [2], capacity=3))
  let g = d.freeze()
  let p = g.verify_with_limits([0, 0, 1], [2])
  let raw = p.encode_bundle()
  let b = decode_bundle(raw[:])
  assert_eq(b.graph().actor_name(0), Some("frame"))
  assert_eq(b.plan().capacities(), [2])
  assert_eq(b.plan().encode_bundle(), raw)
  let overflow = b"MRB\x01\xff\xff\xff\xff"
  assert_true(
    try {
      ignore(decode_bundle(overflow[:]))
      false
    } catch {
      InvalidWire => true
      _ => false
    },
  )
}
