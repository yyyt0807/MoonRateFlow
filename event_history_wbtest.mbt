///|
test "monotone token provenance returns the firing carrying the last required token" {
  let h = BoundaryHistory::new()
  h.record(2L, 1)
  h.record(5L, 3)
  h.record(6L, 7)
  assert_eq(h.arrival(1L), 1)
  assert_eq(h.arrival(2L), 1)
  assert_eq(h.arrival(3L), 3)
  assert_eq(h.arrival(5L), 3)
  assert_eq(h.arrival(6L), 7)
}
