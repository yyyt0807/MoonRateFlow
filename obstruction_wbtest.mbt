///|
test "dead-end witness replay distinguishes incomplete schedule from obstruction" {
  let d = Draft::new()
  ignore(d.actor("source"))
  ignore(d.actor("sink"))
  ignore(d.sdf(0, 1, 2, 3, capacity=4))
  let g = d.freeze()
  assert_true(
    try {
      ignore(g.verify_stall([0]))
      false
    } catch {
      PrefixCanContinue(0) => true
      _ => false
    },
  )
  let stalled = g.verify_stall([0], capacities=[3])
  assert_eq(stalled.reasons(), [
    (0, NeedSpace(0, 2, 1)),
    (1, NeedInput(0, 3, 2)),
  ])
  assert_true(
    try {
      ignore(g.verify_stall([0, 0, 1, 0, 1]))
      false
    } catch {
      PrefixIsComplete => true
      _ => false
    },
  )
}
