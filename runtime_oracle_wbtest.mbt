///|
fn reference_payloads(
  plan : Plan,
  periods : Int32,
) -> (Array[Array[Int32]], Array[Array[Int32]]) {
  let graph = plan.graph
  let samples = Array::makei(graph.channel_count(), i => {
    Array::makei(graph.channels[i].initial, j => i * 100 + j)
  })
  let seen = Array::makei(graph.actor_count(), _ => [])
  let counter = FixedArray::make(graph.actor_count(), 0)
  for _ in 0..<periods {
    for actor in plan.order {
      let phase = counter[actor] % graph.actors[actor].phases
      let mut total = actor + counter[actor]
      for channel in graph.incoming[actor] {
        let n = graph.channels[channel].consumed[phase]
        for i in 0..<n {
          total += samples[channel][i]
        }
        samples[channel] = samples[channel][n:].to_owned()
      }
      seen[actor].push(total)
      for channel in graph.outgoing[actor] {
        for i in 0..<graph.channels[channel].produced[phase] {
          samples[channel].push((total + channel + i) % 1009)
        }
      }
      counter[actor] += 1
    }
  }
  (samples, seen)
}

///|
fn run_payloads(
  plan : Plan,
  periods : Int32,
) -> (Array[Array[Int32]], Array[Array[Int32]]) raise {
  let graph = plan.graph
  let seed = Array::makei(graph.channel_count(), i => {
    Array::makei(graph.channels[i].initial, j => i * 100 + j)
  })
  let seen = Array::makei(graph.actor_count(), _ => [])
  let handlers : Array[Handler[Int32]] = Array::makei(graph.actor_count(), actor => {
    (f, inputs) => {
      let mut total = actor + seen[actor].length()
      for port in inputs {
        for token in port {
          total += token
        }
      }
      seen[actor].push(total)
      Ok(
        f
        .outputs()
        .map(port => {
          Array::makei(port.count, i => (total + port.channel + i) % 1009)
        }),
      )
    }
  })
  let engine = Machine::new(plan, seed[:])
  for _ in 0..<periods {
    ignore(engine.run_period(handlers[:]))
  }
  let queues = Array::makei(graph.channel_count(), i => engine.contents(i))
  (queues, seen)
}

///|
test "compiled and waved schedules agree with an independent FIFO payload model" {
  let mut feasible = 0
  for i in 1..<120 {
    let g = small_cycle(i.reinterpret_as_uint() * 190889U)
    guard g.compile() is Scheduled(p) else { continue }
    let base = reference_payloads(p, 5)
    assert_eq(run_payloads(p, 5), base)
    let dag = p.event_dag()
    let permutation = []
    for wave in dag.waves() {
      for j in 0..<wave.length() {
        permutation.push(wave[wave.length() - j - 1])
      }
    }
    assert_eq(run_payloads(dag.reorder(permutation[:]), 5), base)
    feasible += 1
  }
  assert_true(feasible > 20)
}

///|
test "wrong last output and period overflow never consume the first input" {
  let d = Draft::new()
  for _ in 0..<2 {
    ignore(d.actor("copy"))
  }
  ignore(d.sdf(0, 0, 1, 1, initial=1, capacity=1))
  ignore(d.sdf(0, 1, 1, 1, capacity=1))
  let p = d.freeze().verify([0, 1])
  let m = Machine::new(p, [[7], []])
  assert_true(
    try {
      ignore(m.step((_, _) => Ok([[8], []])))
      false
    } catch {
      WrongOutputTokens(1, 1, 0) => true
      _ => false
    },
  )
  assert_eq(m.position(), 0)
  assert_eq(m.contents(0), [7])
  let t = p.restore_at(1, 0xffff_ffff_ffff_ffffUL, [[7], [9]])
  assert_true(
    try {
      ignore(t.step((_, _) => Ok([])))
      false
    } catch {
      PeriodCounterOverflow => true
      _ => false
    },
  )
  assert_eq(t.contents(1), [9])
  assert_eq(t.position(), 1)
}
