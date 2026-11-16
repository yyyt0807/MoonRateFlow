///|
test "ready actor queue deduplicates and wraps without spilling" {
  let q = Ready::new(3)
  q.put(0)
  q.put(2)
  q.put(2)
  assert_eq(q.take(), Some(0))
  q.put(1)
  q.put(0)
  assert_eq(q.take(), Some(2))
  assert_eq(q.take(), Some(1))
  assert_eq(q.take(), Some(0))
  assert_eq(q.take(), None)
}
