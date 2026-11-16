///|
test "runner resumes mid-period and stops exactly at the boundary" {
  let d = Draft::new()
  ignore(d.actor("source"))
  ignore(d.actor("sink"))
  ignore(d.sdf(0, 1, 3, 1, capacity=3))
  guard d.freeze().compile() is Scheduled(p) else { fail("plan expected") }
  let m : Machine[Int32] = Machine::new(p, [[]])
  let mut total = 0
  let handlers : Array[Handler[Int32]] = [
    (_, _) => Ok([[1, 2, 3]]),
    (_, tokens) => {
      total += tokens[0][0]
      Ok([])
    },
  ]
  assert_eq(m.run(handlers[:], 2), 2)
  assert_eq(m.position(), 2)
  assert_eq(m.contents(0), [2, 3])
  assert_eq(m.run_period(handlers[:]), 2)
  assert_eq(total, 6)
  assert_eq(m.periods(), 1UL)
  assert_eq(m.run_period(handlers[:]), 4)
  assert_eq(total, 12)
}

///|
test "empty graph runtime never increments its period" {
  guard Draft::new().freeze().compile() is Scheduled(p) else {
    fail("empty plan expected")
  }
  let x : Machine[Int32] = Machine::new(p, [])
  assert_eq(x.run([], 8), 0)
  assert_false(x.step((_, _) => Err("not expected")))
  assert_eq(x.periods(), 0UL)
}
