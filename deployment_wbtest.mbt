///|
test "instant synchronization must not reserve a free worker until the barrier" {
  let d = Draft::new()
  for name in ["short", "long", "barrier", "other"] {
    ignore(d.actor(name))
  }
  ignore(d.sdf(1, 2, 1, 1, capacity=1))
  let dag = d.freeze().verify([0, 1, 2, 3]).event_dag()
  let p = dag.schedule_timed([10, 100, 0, 10], 2)
  assert_eq(p.makespan(), 100L)
  assert_eq(p.events()[2].start, 100L)
  assert_eq(p.events()[3].start, 10L)
  assert_eq(p.execution_plan().order(), [0, 1, 3, 2])
}

///|
test "priority, per-worker slack, deadline proof and complete negative evidence" {
  let dag = independent_timing_fixture()
  let p = dag.schedule_priority([3, 2, 4], 2)
  assert_eq(p.makespan(), 5L)
  assert_eq(p.slack(5L), [0L, 0L, 1L])
  assert_true(p.proven_optimal())
  assert_eq(p.execution_plan().order(), [0, 2, 1])
  assert_true(dag.fit_deadline([3, 2, 4], 4L, 2) is DeadlineImpossible(5L))
  assert_true(dag.fit_deadline([3, 2, 4], 5L, 2, max_checks=5L) is Undecided(0))
  guard dag.fit_deadline([3, 2, 4], 5L, 2, max_checks=6L) is Meets(found, true) else {
    abort("missing feasible plan")
  }
  assert_eq(found.events(), p.events())
  assert_true(
    try {
      ignore(p.slack(4L))
      false
    } catch {
      InvalidDeadline(_) => true
      _ => false
    },
  )
  let empty = Draft::new().freeze().verify([]).event_dag()
  assert_true(empty.fit_deadline([], 0L, 1, max_checks=0L) is Meets(_, true))
  assert_eq(empty.schedule_priority([], 1).slack(0L), [])
  assert_true(dag.fit_deadline([0, 0, 0], 0L, 1) is Meets(_, true))
  assert_true(
    dag.fit_deadline([2147483647, 2147483647, 2], 4294967295L, 1)
    is DeadlineImpossible(4294967296L),
  )
}

///|
test "both heuristics may miss a feasible split and cannot certify worker minimality" {
  let d = Draft::new()
  for i in 0..<5 {
    ignore(d.actor(i.to_string()))
  }
  let dag = d.freeze().verify([0, 1, 2, 3, 4]).event_dag()
  let costs = [3, 3, 2, 2, 2]
  assert_true(dag.fit_deadline(costs[:], 6L, 2) is Undecided(1))
  assert_true(
    dag.search_deadline(costs[:], 6L, 2, max_states=1) is Inconclusive(1),
  )
  guard dag.search_deadline(costs[:], 6L, 2) is Feasible(exact, _) else {
    abort("missed a legal 3+3 / 2+2+2 packing")
  }
  assert_eq(exact.makespan(), 6L)
  assert_true(exact.proven_optimal())
  assert_eq(exact.execution_plan().size(), 5)
  // Three jobs of length 3 cannot fit in two bins of length 5, despite a lower bound of 5.
  assert_true(dag.search_deadline([3, 3, 3, 0, 0], 5L, 2) is Infeasible(_))
  assert_true(dag.fit_deadline(costs[:], 6L, 3) is Meets(_, false))
  // Independent witness [3+3] and [2+2+2].
  let witness : Array[TimedEvent] = Array::makei(5, i => {
    let start = [0L, 3L, 0L, 2L, 4L][i]
    {
      event: i,
      worker: if i < 2 {
        0
      } else {
        1
      },
      start,
      finish: start + costs[i].to_int64(),
    }
  })
  assert_true(dag.verify_timing(costs[:], 2, witness[:]).proven_optimal())
}

///|
test "slack follows worker order, precedence and invisible zero-length synchronization" {
  let d = Draft::new()
  for i in 0..<4 {
    ignore(d.actor(i.to_string()))
  }
  ignore(d.sdf(0, 2, 1, 1))
  ignore(d.sdf(2, 3, 1, 1))
  let dag = d.freeze().verify([0, 1, 2, 3]).event_dag()
  let p = dag.schedule_priority([3, 4, 0, 2], 2)
  assert_eq(p.slack(5L), [0L, 1L, 0L, 0L])
  assert_eq(p.slack(8L), [3L, 4L, 3L, 3L])
  assert_true(dag.fit_deadline([3, 4, 0, 2], 4L, 4) is DeadlineImpossible(5L))
  assert_true(
    try {
      ignore(dag.schedule_priority([3, 4, 0, 2], 2, max_checks=7L))
      false
    } catch {
      TimingBudget(_, _) => true
      _ => false
    },
  )
}

///|
test "slack can be applied simultaneously on generated CSDF plans and replayed" {
  let mut checked = 0
  for seed in 1..<121 {
    guard small_cycle(seed.reinterpret_as_uint() * 881441U).compile()
      is Scheduled(plan) else {
      continue
    }
    let dag = plan.pin_peaks().event_dag()
    let costs = Array::makei(dag.size(), i => (i + seed) % 4)
    for workers in 1..<4 {
      let p = dag.schedule_priority(costs[:], workers)
      ignore(
        dag.verify_timing(costs[:], workers, p.events()[:]).execution_plan(),
      )
      let slack = p.slack(p.makespan() + 2L)
      let delayed = p
        .events()
        .map(e => {
          let shift = slack[e.event]
          assert_true(shift >= 2L)
          { ..e, start: e.start + shift, finish: e.finish + shift, }
        })
      let late = dag.verify_timing(costs[:], workers, delayed[:])
      assert_eq(late.makespan(), p.makespan() + 2L)
      assert_eq(late.execution_plan().capacities(), plan.peaks())
      checked += 1
    }
  }
  assert_true(checked > 60)
}

///|
test "deadline verdicts agree with exhaustive two-worker partitions on 256 independent jobs sets" {
  let d = Draft::new()
  for i in 0..<4 {
    ignore(d.actor(i.to_string()))
  }
  let dag = d.freeze().verify([0, 1, 2, 3]).event_dag()
  for seed in 0..<256 {
    let costs = Array::makei(4, i => (seed >> (i * 2)) & 3)
    let total = costs.fold(init=0, fn(s, x) { s + x })
    let mut optimum = total
    for partition in 0..<16 {
      let mut left = 0
      for i, value in costs {
        if ((partition >> i) & 1) == 1 {
          left += value
        }
      }
      optimum = optimum.min(left.max(total - left))
    }
    for deadline in 0..<13 {
      match dag.search_deadline(costs[:], deadline.to_int64(), 2) {
        Feasible(p, _) => {
          assert_true(optimum <= deadline)
          assert_true(p.makespan() <= deadline.to_int64())
          assert_eq(p.execution_plan().size(), 4)
        }
        Infeasible(_) => assert_true(optimum > deadline)
        Inconclusive(_) => abort("small instance exhausted search")
      }
      match dag.fit_deadline(costs[:], deadline.to_int64(), 2) {
        DeadlineImpossible(lb) => {
          assert_true(optimum > deadline)
          assert_true(lb <= optimum.to_int64())
        }
        Meets(p, certified) => {
          assert_true(optimum <= deadline)
          if certified {
            assert_eq(p.worker_count(), if total <= deadline { 1 } else { 2 })
          }
          assert_true(p.makespan() <= deadline.to_int64())
          assert_true(p.makespan() >= optimum.to_int64())
          if p.proven_optimal() {
            let best = if p.worker_count() == 1 { total } else { optimum }
            assert_eq(p.makespan(), best.to_int64())
          }
        }
        Undecided(attempts) => assert_true(attempts > 0)
      }
    }
  }
}
