///|
test "freezing severs draft mutation and exported rates do not alias" {
  let d = Draft::new()
  let a = d.actor("a")
  let b = d.actor("b")
  let rates = [2]
  let c = d.channel(a, b, rates[:], [1])
  let g = d.freeze()
  rates[0] = 99
  ignore(d.actor("new"))
  guard g.rates(c) is Some((out, _)) else { fail("missing channel") }
  out[0] = 80
  assert_eq(g.rates(c), Some(([2], [1])))
  assert_eq(g.actor_count(), 2)
  assert_eq(g.actor_name(2), None)
}
