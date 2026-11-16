///|
test "weak components include isolated actors and reverse edges" {
  let d = Draft::new()
  for i in 0..<6 {
    ignore(d.actor(i.to_string()))
  }
  ignore(d.sdf(3, 1, 1, 1))
  ignore(d.sdf(3, 0, 1, 1))
  ignore(d.sdf(0, 3, 1, 1))
  ignore(d.sdf(2, 5, 1, 1))
  assert_eq(d.freeze().components(), [[0, 1, 3], [2, 5], [4]])
}
