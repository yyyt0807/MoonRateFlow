///|
test "profile counts idle steps without scanning every channel per firing" {
  let d = Draft::new()
  ignore(d.actor("source"))
  ignore(d.actor("sink"))
  ignore(d.actor("idle"))
  ignore(d.sdf(0, 1, 2, 1, capacity=2))
  let g = d.freeze()
  let p = g.verify([2, 0, 1, 1])
  assert_eq(p.profile(), [
    {
      peak: 2,
      peak_after_step: Some(1),
      empty_after: 2,
      full_after: 1,
      transferred: 2L,
    },
  ])
}
