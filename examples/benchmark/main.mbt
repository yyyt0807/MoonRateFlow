///|
fn fan_in(width : Int32) -> @flow.Graph raise {
  let d = @flow.Draft::new()
  let join = d.actor("wide join")
  let delayed = d.actor("late source", phases=2)
  for i in 0..<width {
    let source = d.actor(i.to_string())
    ignore(d.sdf(source, join, 1, 1, initial=1, capacity=2))
  }
  ignore(d.channel(delayed, join, [0, 1], [1], capacity=1))
  d.freeze()
}

///|
fn long_chain() -> @flow.Graph raise {
  let d = @flow.Draft::new()
  let source = d.actor("large batches")
  let stage = d.actor("map once")
  let sink = d.actor("groups of three")
  ignore(d.sdf(source, stage, 12000, 1, capacity=12000))
  ignore(d.sdf(stage, sink, 1, 3, capacity=3))
  d.freeze()
}

///|
fn profile(graph : @flow.Graph) -> @flow.CompileProfile {
  graph.compile_profile() catch {
    _ => abort("invalid benchmark graph")
  }
}

///|
fn measure(label : String, graph : @flow.Graph) -> Unit raise {
  let probe = profile(graph)
  guard probe.outcome() is @flow.Scheduled(plan) else {
    abort("benchmark graph stalled")
  }
  let checked = graph.verify(plan.order()[:])
  assert_eq(checked.peaks(), plan.peaks())
  let checks = probe.readiness_checks()
  let steps = plan.size()
  let slots = plan.total_buffer_tokens()
  println(
    "\{label}: \{steps} firings, \{checks} readiness checks, \{slots} slots",
  )
  let bench = @bench.Bench()
  bench.bench(name=label, () => bench.keep(profile(graph)), count=7)
  println(bench.dump_summaries())
}

///|
fn main raise {
  measure("fan-in 500", fan_in(500))
  measure("large rate ratio", long_chain())
}
