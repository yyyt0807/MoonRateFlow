///|
test "capacity queue orders by total allocation, breaking ties by insertion" {
  let q : CapQueue = { heap: [], }
  for
    (total, serial) in [(70L, 4), (5L, 8), (70L, 3), (4L, 2), (5L, 6), (1L, 1)] {
    q.insert({ caps: FixedArray::make(0, 0), total, serial, })
  }
  let actual = []
  while q.remove() is Some(node) {
    actual.push(node.serial)
  }
  assert_eq(actual, [1, 2, 6, 8, 3, 4])
}
