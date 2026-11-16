///|
test "rate compiler reschedules a previously blocked producer when space opens" {
  let d = Draft::new()
  ignore(d.actor("a"))
  ignore(d.actor("b"))
  ignore(d.sdf(0, 1, 2, 3, capacity=4))
  let g = d.freeze()
  guard g.compile() is Scheduled(p) else { fail("valid plan expected") }
  assert_eq(p.order(), [0, 0, 1, 0, 1])
  assert_eq(g.verify(p.order()[:]).peaks(), [4])
}

///|
test "feedback without initial delay identifies an input obstruction" {
  let d = Draft::new()
  ignore(d.actor("a"))
  ignore(d.actor("b"))
  ignore(d.sdf(0, 1, 1, 1, capacity=3))
  ignore(d.sdf(1, 0, 1, 1, capacity=3))
  guard d.freeze().compile() is Blocked(b) else {
    fail("cycle should be blocked")
  }
  assert_eq(b.prefix(), [])
  assert_eq(b.reasons(), [(0, NeedInput(1, 1, 0)), (1, NeedInput(0, 1, 0))])
}

///|
test "both wait for capacity when opposing buffers are already full" {
  let d = Draft::new()
  ignore(d.actor("phase0", phases=2))
  ignore(d.actor("phase1", phases=2))
  ignore(d.channel(0, 1, [1, 0], [0, 1], capacity=1, initial=1))
  ignore(d.channel(1, 0, [1, 0], [0, 1], capacity=1, initial=1))
  guard d.freeze().compile() is Blocked(b) else {
    fail("full cycle should be blocked")
  }
  assert_eq(b.reasons(), [(0, NeedSpace(0, 1, 0)), (1, NeedSpace(1, 1, 0))])
}
