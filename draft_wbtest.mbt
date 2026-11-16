///|
test "actors have deterministic dense ids and a positive phase count" {
  let d = Draft::new()
  assert_eq(d.actor("single"), 0)
  assert_eq(d.actor("alternating", phases=4), 1)
  assert_true(
    try {
      ignore(d.actor("bad", phases=0))
      false
    } catch {
      InvalidPhaseCount(0) => true
      _ => false
    },
  )
  assert_eq(d.actor_count(), 2)
}
