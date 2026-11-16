///|
test "feedback diagnostics report edges and delays but do not reject zero-read phases" {
  let d = Draft::new()
  ignore(d.actor("l", phases=2))
  ignore(d.actor("r", phases=2))
  ignore(d.actor("s"))
  ignore(d.channel(0, 1, [1, 0], [0, 1], capacity=1))
  ignore(d.channel(1, 0, [1, 0], [0, 1], capacity=1))
  ignore(d.channel(0, 2, [1, 0], [1], capacity=1))
  let g = d.freeze()
  assert_eq(g.feedback_regions(), [
    { actors: [0, 1], channels: [0, 1], delay_tokens: 0L, },
  ])
  assert_true(g.compile() is Scheduled(_))
}
