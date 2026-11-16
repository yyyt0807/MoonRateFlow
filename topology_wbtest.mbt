///|
test "iteration separates directed feedback regions from downstream actors" {
  let d = Draft::new()
  for _ in 0..<5 {
    ignore(d.actor("node"))
  }
  for (a, b) in [(0, 1), (1, 0), (0, 2), (2, 2), (2, 3), (3, 4), (4, 3)] {
    ignore(d.sdf(a, b, 1, 1))
  }
  assert_eq(d.freeze().strong_components(), [[0, 1], [2], [3, 4]])
}
