///|
test "a full self-loop consumes its input before checking output space" {
  let d = Draft::new()
  ignore(d.actor("delay"))
  ignore(d.sdf(0, 0, 2, 2, capacity=2, initial=2))
  let g = d.freeze()
  let s = Execution::new(g, g.balance(), g.configured_caps())
  assert_eq(s.blocked(0), None)
  s.fire(0)
  assert_true(s.closed())
  assert_eq(s.peaks[0], 2)
}

///|
test "a zero-production phase may run with a full outgoing buffer" {
  let d = Draft::new()
  ignore(d.actor("source", phases=2))
  ignore(d.actor("dest"))
  ignore(d.channel(0, 1, [0, 2], [2], capacity=2, initial=2))
  let g = d.freeze()
  let s = Execution::new(g, g.balance(), g.configured_caps())
  assert_eq(s.blocked(0), None)
  s.fire(0)
  assert_eq(s.blocked(0), Some(NeedSpace(0, 2, 0)))
  s.fire(1)
  s.fire(0)
  assert_true(s.closed())
}
