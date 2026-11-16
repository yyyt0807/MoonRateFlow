///|
fn opposing_phases() -> Graph raise {
  let d = Draft::new()
  ignore(d.actor("a", phases=2))
  ignore(d.actor("b", phases=2))
  ignore(d.channel(0, 1, [1, 0], [0, 1], initial=1, capacity=8))
  ignore(d.channel(1, 0, [1, 0], [0, 1], initial=1, capacity=8))
  d.freeze()
}

///|
test "exact total budget search distinguishes infeasible, limited and optimal" {
  let g = opposing_phases()
  assert_true(g.fit_budget(2L) is BudgetImpossible(1))
  assert_true(g.fit_budget(3L, max_states=1) is SearchLimited(1, _))
  guard g.fit_budget(3L) is Optimal(p, 2) else {
    fail("optimal allocation expected")
  }
  assert_eq(p.total_buffer_tokens(), 3L)
  assert_true(p.capacities() == [1, 2] || p.capacities() == [2, 1])
}

///|
test "a small analytic bound cannot mask an input-only deadlock" {
  let d = Draft::new()
  ignore(d.actor("a"))
  ignore(d.actor("b"))
  ignore(d.sdf(0, 1, 1, 1))
  ignore(d.sdf(1, 0, 1, 1))
  assert_true(d.freeze().fit_budget(99L) is BudgetImpossible(1))
}
