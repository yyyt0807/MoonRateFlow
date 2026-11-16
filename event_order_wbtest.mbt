///|
test "reordering independent pipelines respects feedback and FIFO fills" {
  let d = Draft::new()
  for _ in 0..<4 {
    ignore(d.actor("stage"))
  }
  ignore(d.sdf(0, 1, 2, 1, capacity=2))
  ignore(d.sdf(2, 3, 1, 1, capacity=1, initial=1))
  let p = d.freeze().verify([0, 1, 1, 3, 2])
  let dag = p.event_dag()
  assert_eq(dag.waves(), [[0, 3], [1, 4], [2]])
  assert_eq(dag.reorder([3, 0, 4, 1, 2]).order(), [3, 0, 2, 1, 1])
  assert_true(
    try {
      ignore(dag.reorder([4, 0, 3, 1, 2]))
      false
    } catch {
      MissingPredecessor(4, 3) => true
      _ => false
    },
  )
}
