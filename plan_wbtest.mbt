///|
test "independent period replay catches both missing input and full output" {
  let d = Draft::new()
  ignore(d.actor("write"))
  ignore(d.actor("read"))
  ignore(d.sdf(0, 1, 2, 1, capacity=2))
  let g = d.freeze()
  let p = g.verify([0, 1, 1])
  assert_eq(p.peaks(), [2])
  assert_eq(p.repetition().firings(), [1, 2])
  assert_true(
    try {
      ignore(g.verify([1, 0, 1]))
      false
    } catch {
      BlockedStep(0, 1, NeedInput(0, 1, 0)) => true
      _ => false
    },
  )
  assert_true(
    try {
      ignore(g.verify([0, 0, 1]))
      false
    } catch {
      ActorOutOfPeriod(1, 0) => true
      _ => false
    },
  )
}
