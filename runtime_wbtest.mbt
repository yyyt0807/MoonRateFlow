///|
test "machine initialization checks needed tokens before exposing a runtime" {
  let d = Draft::new()
  ignore(d.actor("rotate"))
  ignore(d.sdf(0, 0, 2, 2, initial=2, capacity=99))
  guard d.freeze().compile() is Scheduled(p) else { fail("plan expected") }
  assert_eq(p.total_buffer_tokens(), 2L)
  assert_true(
    try {
      ignore(Machine::new(p, [[1]], max_tokens=100))
      false
    } catch {
      WrongInitialTokens(0, 2, 1) => true
      _ => false
    },
  )
  assert_true(
    try {
      ignore(Machine::new(p, [[1, 2]], max_tokens=1))
      false
    } catch {
      BufferBudgetExceeded(2L, 1) => true
      _ => false
    },
  )
  let seed = [1, 2]
  let m = Machine::new(p, [seed], max_tokens=2)
  seed[0] = 9
  assert_eq(m.contents(0), [1, 2])
  guard m.next() is Some(f) else { fail("firing expected") }
  assert_eq(f.inputs(), [{ channel: 0, count: 2, }])
}
