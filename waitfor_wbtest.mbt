///|
test "wait report traces input cycles and out-of-space chains to completed actors" {
  let duplicate = Draft::new()
  ignore(duplicate.actor("a"))
  ignore(duplicate.actor("b"))
  ignore(duplicate.sdf(0, 1, 1, 1, capacity=2))
  ignore(duplicate.sdf(1, 0, 1, 1, capacity=2))
  let g = duplicate.freeze()
  assert_eq(g.explain_wait([]).cycles, [[0, 1]])
  assert_eq(g.explain_wait([]).completed_peers, [])
  let d = Draft::new()
  ignore(d.actor("s", phases=2))
  ignore(d.actor("t"))
  ignore(d.channel(0, 1, [1, 1], [2], initial=2, capacity=2))
  // The sink consumes its only firing; the source can still close.
  let p = d.freeze()
  assert_true(
    try {
      ignore(p.explain_wait([1]))
      false
    } catch {
      PrefixCanContinue(0) => true
      _ => false
    },
  )
}

///|
test "wait report includes a one-actor self-loop obstruction" {
  let d = Draft::new()
  ignore(d.actor("loop"))
  ignore(d.sdf(0, 0, 1, 1, capacity=1))
  let x = d.freeze().explain_wait([])
  assert_eq(x.edges, [{ actor: 0, peer: 0, reason: NeedInput(0, 1, 0), }])
  assert_eq(x.cycles, [[0]])
}
