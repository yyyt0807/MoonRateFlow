///|
test "checking a cap override uses a fresh private vector" {
  let d = Draft::new()
  ignore(d.actor("write"))
  ignore(d.actor("read"))
  ignore(d.sdf(0, 1, 2, 3, capacity=4))
  let g = d.freeze()
  assert_eq(g.capacity_lower_bounds(), [3])
  guard g.compile_with_limits([3]) is Blocked(_) else {
    fail("three tokens cannot hold two writes")
  }
  let caps = [4]
  guard g.compile_with_limits(caps[:]) is Scheduled(p) else {
    fail("expected schedule")
  }
  caps[0] = 2
  assert_eq(p.capacities(), [4])
}
