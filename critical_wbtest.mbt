///|
test "critical path chooses the heavier of two independent input paths" {
  let d = Draft::new()
  for _ in 0..<4 {
    ignore(d.actor("stage"))
  }
  for (a, b) in [(0, 2), (1, 2), (2, 3)] {
    ignore(d.sdf(a, b, 1, 1, capacity=1))
  }
  let dag = d.freeze().verify([0, 1, 2, 3]).event_dag()
  assert_eq(dag.critical([2, 6, 4, 8]), { cost: 18L, events: [1, 2, 3], })
  assert_true(
    try {
      ignore(dag.critical([0, 0, -1, 0]))
      false
    } catch {
      InvalidCost(2, -1) => true
      _ => false
    },
  )
}
