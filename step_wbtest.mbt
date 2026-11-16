///|
test "firing descriptors retain channel insertion order and zero-rate ports" {
  let d = Draft::new()
  ignore(d.actor("a", phases=2))
  ignore(d.actor("b"))
  ignore(d.channel(0, 1, [0, 2], [1]))
  ignore(d.channel(0, 1, [1, 3], [2]))
  let g = d.freeze()
  assert_eq(
    g.ports(0, 0),
    Some(([], [{ channel: 0, count: 0, }, { channel: 1, count: 1, }])),
  )
  assert_eq(
    g.ports(1, 0),
    Some(([{ channel: 0, count: 1, }, { channel: 1, count: 2, }], [])),
  )
  assert_eq(g.ports(0, 2), None)
}
