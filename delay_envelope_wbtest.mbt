///|
test "delay synthesis uses exact prefix extrema and keeps consume-before-produce" {
  let d = Draft::new()
  ignore(d.actor("left", phases=2))
  ignore(d.actor("right"))
  ignore(d.channel(0, 1, [0, 2], [2], capacity=9))
  ignore(d.channel(0, 0, [1, 1], [2, 0], capacity=4))
  let ranges = d.freeze().delay_envelopes([1, 0, 0])
  assert_eq(ranges, [
    {
      channel: 0,
      min_initial: 2L,
      max_initial: 9L,
      min_capacity: 2L,
      limiting_read: Some(0),
      limiting_write: None,
    },
    {
      channel: 1,
      min_initial: 2L,
      max_initial: 4L,
      min_capacity: 2L,
      limiting_read: Some(1),
      limiting_write: None,
    },
  ])
}

///|
test "period orders can be impossible for all initial markings at the same capacity" {
  let d = Draft::new()
  ignore(d.actor("source"))
  ignore(d.actor("sink"))
  ignore(d.sdf(0, 1, 2, 3, capacity=3))
  let env = d.freeze().delay_envelopes([0, 0, 0, 1, 1])[0]
  assert_eq(env.min_initial, 0L)
  assert_eq(env.max_initial, -3L)
  assert_eq(env.limiting_write, Some(2))
}
