///|
test "pinning a validated peak prevents event reordering from growing buffers" {
  let d = Draft::new()
  ignore(d.actor("produce", phases=2))
  ignore(d.actor("consume", phases=2))
  ignore(d.channel(0, 1, [1, 1], [1, 1], capacity=2))
  let g = d.freeze()
  let p = g.verify([0, 1, 0, 1])
  assert_eq(p.peaks(), [1])
  let wide = p.event_dag().reorder([0, 2, 1, 3])
  assert_eq(wide.peaks(), [2])
  let pinned = p.pin_peaks()
  assert_eq(pinned.capacities(), [1])
  assert_eq(p.capacities(), [2])
  let dag = pinned.event_dag()
  assert_true(
    try {
      ignore(dag.reorder([0, 2, 1, 3]))
      false
    } catch {
      MissingPredecessor(2, 1) => true
      _ => false
    },
  )
  assert_eq(g.decode_plan(pinned.encode()[:]).peaks(), [1])
}
