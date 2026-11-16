///|
test "capacity optimizer distinguishes analytic lower bound from schedulable minimum" {
  let d = Draft::new()
  ignore(d.actor("source"))
  ignore(d.actor("sink"))
  ignore(d.sdf(0, 1, 2, 3, capacity=50))
  let g = d.freeze()
  guard g.tighten() is Fit(p, 2, true) else {
    fail("expected minimal single capacity")
  }
  assert_eq(p.capacities(), [4])
  assert_eq(g.verify_with_limits(p.order()[:], p.capacities()[:]).peaks(), [4])
  guard g.tighten(max_probes=0) is Fit(q, 0, false) else {
    fail("budget exhaustion expected")
  }
  assert_eq(q.capacities(), [6])
}

///|
test "periodic plan minimization may need feedback slack larger than phase rates" {
  let d = Draft::new()
  ignore(d.actor("writer", phases=2))
  ignore(d.actor("reader", phases=2))
  ignore(d.channel(0, 1, [1, 0], [0, 1], capacity=3, initial=1))
  ignore(d.channel(1, 0, [1, 0], [0, 1], capacity=3, initial=1))
  let g = d.freeze()
  guard g.tighten() is Fit(p, _, true) else { fail("feedback should run") }
  let caps = p.capacities()
  assert_true(caps == [1, 2] || caps == [2, 1])
}
