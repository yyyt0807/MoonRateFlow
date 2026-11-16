///|
test "FIFO wraps, reads without consuming, and clears retired reference slots" {
  let q = Ring::new(3)
  q.push("a")
  q.push("b")
  q.push("c")
  assert_eq(q.read(2), ["a", "b"])
  q.drop(2)
  assert_eq(q.data[0], None)
  q.push("d")
  q.push("e")
  assert_eq(q.read(3), ["c", "d", "e"])
  q.drop(3)
  assert_eq(q.used, 0)
}
