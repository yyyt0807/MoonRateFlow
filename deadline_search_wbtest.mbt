///|
test "deadline search respects a delayed barrier, repeated ports and actor order" {
  let d = Draft::new()
  for name in ["source", "barrier", "sink", "free"] {
    ignore(d.actor(name))
  }
  ignore(d.sdf(0, 1, 1, 1, capacity=1))
  ignore(d.sdf(0, 1, 1, 1, capacity=1))
  ignore(d.sdf(1, 2, 1, 1, capacity=1))
  let dag = d.freeze().verify([0, 1, 2, 3]).event_dag()
  // One worker can always run the chain while the other runs the fourth job.
  for seed in 0..<256 {
    let costs = Array::makei(4, i => (seed >> (2 * i)) & 3)
    let limit = (costs[0] + costs[1] + costs[2]).max(costs[3]).to_int64()
    guard dag.search_deadline(costs[:], limit, 2) is Feasible(p, _) else {
      abort("missed parallel chain")
    }
    assert_eq(p.makespan(), limit)
    assert_eq(p.execution_plan().size(), 4)
    assert_true(p.events()[1].start >= p.events()[0].finish)
    assert_true(p.events()[2].start >= p.events()[1].finish)
    if limit > 0L {
      assert_true(dag.search_deadline(costs[:], limit - 1L, 2) is Infeasible(0))
    }
  }
}

///|
test "deadlines distinguish zero states, exact last state and invalid budgets" {
  let empty = Draft::new().freeze().verify([]).event_dag()
  assert_true(empty.search_deadline([], 0L, 1, max_states=0) is Inconclusive(0))
  assert_true(empty.search_deadline([], 0L, 1, max_states=1) is Feasible(_, 1))
  let dag = independent_timing_fixture()
  assert_true(
    dag.search_deadline([1, 1, 1], 3L, 1, max_states=3) is Inconclusive(3),
  )
  assert_true(
    dag.search_deadline([1, 1, 1], 3L, 1, max_states=4) is Feasible(_, 4),
  )
  assert_true(
    dag.search_deadline([2147483647, 2147483647, 2], 4294967296L, 1)
    is Feasible(_, _),
  )
  assert_true(
    try {
      ignore(dag.search_deadline([0, 0, 0], -1L, 1))
      false
    } catch {
      InvalidDeadline(-1L) => true
      _ => false
    },
  )
  assert_true(
    try {
      ignore(dag.search_deadline([0, 0, 0], 0L, 1, max_states=-1))
      false
    } catch {
      TimingBudget(_, _) => true
      _ => false
    },
  )
  let d = Draft::new()
  for i in 0..<17 {
    ignore(d.actor(i.to_string()))
  }
  let big = d.freeze().verify(Array::makei(17, i => i)[:]).event_dag()
  assert_true(
    big.search_deadline(Array::make(17, 1)[:], 17L, 1) is Inconclusive(0),
  )
}

///|
test "free-slot dependencies prevent starting a second producer before the first read" {
  let d = Draft::new()
  ignore(d.actor("write", phases=2))
  ignore(d.actor("read", phases=2))
  ignore(d.channel(0, 1, [1, 1], [1, 1], capacity=1))
  let plan = d.freeze().verify([0, 1, 0, 1])
  let dag = plan.event_dag()
  assert_true(dag.search_deadline([1, 2, 3, 4], 9L, 2) is Infeasible(0))
  guard dag.search_deadline([1, 2, 3, 4], 10L, 2) is Feasible(p, _) else {
    abort("serialized pipeline")
  }
  assert_eq(p.events().map(t => t.start), [0L, 1L, 3L, 6L])
  assert_eq(p.execution_plan().order(), plan.order())
}
