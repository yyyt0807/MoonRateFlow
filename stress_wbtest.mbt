///|
test "long primitive period remains stack-safe and closes at declared peaks" {
  let d = Draft::new()
  ignore(d.actor("producer"))
  ignore(d.actor("consumer"))
  ignore(d.sdf(0, 1, 211, 223, capacity=500))
  let g = d.freeze()
  guard g.compile() is Scheduled(p) else {
    fail("balanced buffered chain should compile")
  }
  assert_eq(p.repetition().cycles(), [223, 211])
  assert_eq(p.size(), 434)
  let reduced = g.fit_budget(433L)
  guard reduced is Optimal(minimum, _) else { fail("optimum proof expected") }
  assert_eq(minimum.total_buffer_tokens(), 433L)
  assert_true(g.fit_budget(432L) is BudgetImpossible(_))
}

///|
test "large expansion is bounded and run-length wire plan rechecks all firings" {
  let d = Draft::new()
  ignore(d.actor("wide output"))
  ignore(d.actor("one item"))
  ignore(d.sdf(0, 1, 24000, 1, capacity=24000))
  let g = d.freeze()
  assert_true(
    try {
      ignore(g.compile(max_firings=24000))
      false
    } catch {
      PeriodTooLarge(24000) => true
      _ => false
    },
  )
  guard g.compile() is Scheduled(plan) else { fail("plan expected") }
  assert_eq(plan.size(), 24001)
  assert_eq(plan.runs(), [
    { actor: 0, length: 1, },
    { actor: 1, length: 24000, },
  ])
  assert_true(plan.encode().length() < 32)
  let bytes = plan.encode()
  let replay = g.decode_plan(bytes[:])
  assert_eq(replay.profile()[0].transferred, 24000L)
  assert_eq(replay.peaks(), [24000])
}

///|
test "strong connectivity handles the largest supported actor count" {
  let d = Draft::new()
  for _ in 0..<1024 {
    ignore(d.actor("pipe"))
  }
  for i in 0..<1023 {
    ignore(d.sdf(i, i + 1, 1, 1, capacity=1))
  }
  let g = d.freeze()
  let groups = g.strong_components()
  assert_eq(groups.length(), 1024)
  assert_eq(groups[0], [0])
  assert_eq(groups.last(), Some([1023]))
  guard g.compile() is Scheduled(plan) else { fail("line should compile") }
  assert_eq(plan.order(), Array::makei(1024, i => i))
  assert_eq(plan.event_dag().waves().length(), 1024)
}
