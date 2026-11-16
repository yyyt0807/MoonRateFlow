///|
test "replanning delays preserves the original graph and supplies a seeded actor runtime" {
  let d = Draft::new()
  ignore(d.actor("a"))
  ignore(d.actor("b"))
  ignore(d.sdf(0, 1, 1, 1, capacity=1))
  ignore(d.sdf(1, 0, 1, 1, capacity=1))
  let g = d.freeze()
  assert_true(g.compile() is Blocked(_))
  let plan = g.plan_delays([0, 1])
  assert_eq(plan.graph().channel_info(1).unwrap().initial, 1)
  assert_eq(g.channel_info(1).unwrap().initial, 0)
  let m = Machine::new(plan, [[], [41]])
  let handlers : Array[Handler[Int32]] = [
    (_, input) => Ok([[input[0][0] + 1]]),
    (_, input) => Ok(input),
  ]
  assert_eq(m.run_period(handlers[:]), 2)
  assert_eq(m.contents(1), [42])
}
