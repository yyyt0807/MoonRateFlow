///|
test "minimum positive repetition uses cycle totals and actual phase counts" {
  let d = Draft::new()
  let a = d.actor("a", phases=3)
  let b = d.actor("b", phases=2)
  let c = d.actor("c")
  ignore(d.channel(a, b, [2, 0, 1], [1, 1]))
  ignore(d.actor("isolated"))
  ignore(d.channel(b, c, [0, 2], [3]))
  let r = d.freeze().balance()
  assert_eq(r.cycles(), [2, 3, 2, 1])
  assert_eq(r.firings(), [6, 6, 2, 1])
  assert_eq(r.size(), 15)
}

///|
test "inconsistent parallel channels and self-loops fail balance" {
  let d = Draft::new()
  ignore(d.actor("a"))
  ignore(d.actor("b"))
  ignore(d.sdf(0, 1, 1, 1))
  ignore(d.sdf(0, 1, 2, 1))
  assert_true(
    try {
      ignore(d.freeze().balance())
      false
    } catch {
      InconsistentRates(1) => true
      _ => false
    },
  )
  let e = Draft::new()
  ignore(e.actor("loop"))
  ignore(e.sdf(0, 0, 2, 3, initial=3))
  assert_true(
    try {
      ignore(e.freeze().balance())
      false
    } catch {
      InconsistentRates(0) => true
      _ => false
    },
  )
}

///|
test "large repetition is rejected before integer conversion" {
  let d = Draft::new()
  for i in 0..<5 {
    ignore(d.actor(i.to_string()))
  }
  for i in 0..<4 {
    ignore(d.sdf(i, i + 1, 997, 1))
  }
  assert_true(
    try {
      ignore(d.freeze().balance())
      false
    } catch {
      PeriodTooLarge(100000) => true
      _ => false
    },
  )
}
