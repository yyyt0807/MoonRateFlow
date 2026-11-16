///|
test "partitioned plans retain capacities, back references and standalone closure" {
  let d = Draft::new()
  for _ in 0..<5 {
    ignore(d.actor("node"))
  }
  ignore(d.sdf(3, 1, 1, 1, capacity=4))
  ignore(d.sdf(0, 2, 2, 1, capacity=3))
  let g = d.freeze()
  let p = g.verify_with_limits([3, 0, 1, 2, 4, 2], [1, 2])
  let all = p.partition()
  assert_eq(all.length(), 3)
  let (left, a) = all[0]
  assert_eq(left.original_actors(), [0, 2])
  assert_eq(left.original_channels(), [1])
  assert_eq(a.order(), [0, 1, 1])
  assert_eq(a.capacities(), [2])
  let (right, b) = all[1]
  assert_eq(right.original_actors(), [1, 3])
  assert_eq(b.order(), [1, 0])
  let (single, c) = all[2]
  assert_eq(single.original_actors(), [4])
  assert_eq(c.order(), [0])
}
