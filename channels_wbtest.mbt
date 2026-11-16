///|
test "channel admission validates endpoint, length, rates and delay tokens" {
  let d = Draft::new()
  let a = d.actor("a", phases=2)
  let b = d.actor("b")
  assert_true(
    try {
      ignore(d.sdf(a, b, 2, 1))
      false
    } catch {
      InvalidRateLength(2, 1) => true
      _ => false
    },
  )
  assert_true(
    try {
      ignore(d.channel(a, b, [0, 0], [1]))
      false
    } catch {
      ZeroTotalRate => true
      _ => false
    },
  )
  assert_true(
    try {
      ignore(d.channel(a, b, [1, 0], [1], initial=4, capacity=3))
      false
    } catch {
      InitialOverCapacity(4, 3) => true
      _ => false
    },
  )
  assert_true(
    try {
      ignore(d.channel(a, 9, [1, 0], [1]))
      false
    } catch {
      InvalidActor(9) => true
      _ => false
    },
  )
  assert_eq(d.channel(a, b, [1, 0], [1]), 0)
}
