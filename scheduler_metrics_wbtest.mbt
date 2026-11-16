///|
test "worklist skips unrelated neighbor updates while a fan-in actor waits" {
  let d = Draft::new()
  let sink = d.actor("wide join")
  let late = d.actor("two-phase source", phases=2)
  // The only absent item belongs to the last-declared channel.
  for i in 0..<180 {
    let source = d.actor(i.to_string())
    ignore(d.sdf(source, sink, 1, 1, initial=1, capacity=2))
  }
  ignore(d.channel(late, sink, [0, 1], [1], capacity=1))
  let graph = d.freeze()
  let prof = graph.compile_profile()
  guard prof.outcome() is Scheduled(plan) else {
    fail("fan-in should complete")
  }
  assert_eq(plan.size(), 183)
  assert_eq(prof.readiness_checks(), 184L)
  assert_eq(graph.verify(plan.order()[:]).peaks(), plan.peaks())
}
