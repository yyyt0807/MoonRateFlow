///|
fn independent_timing_fixture() -> EventDag raise {
  let draft = Draft::new()
  for name in ["a", "b", "c"] {
    ignore(draft.actor(name))
  }
  draft.freeze().verify([0, 1, 2]).event_dag()
}

///|
test "timed schedule accounts for worker capacity and checks model deadlines" {
  let dag = independent_timing_fixture()
  let serial = dag.schedule_timed([3, 2, 4], 1)
  let parallel = dag.schedule_timed([3, 2, 4], 2)
  assert_eq(serial.makespan(), 9L)
  assert_true(serial.proven_optimal())
  assert_eq(parallel.makespan(), 6L)
  assert_eq(parallel.lower_bound(), 5L)
  assert_false(parallel.proven_optimal())
  assert_true(parallel.meets_deadline(6L))
  assert_false(parallel.meets_deadline(5L))
  let reversed = parallel.events()
  reversed.rev_in_place()
  assert_eq(dag.verify_timing([3, 2, 4], 2, reversed[:]).makespan(), 6L)
  assert_eq(parallel.execution_plan().size(), 3)
  assert_true(
    try {
      ignore(parallel.meets_deadline(-1L))
      false
    } catch {
      _ => true
    },
  )
}

///|
test "timing verifier rejects overlap duplicate missing duration and worker errors" {
  let dag = independent_timing_fixture()
  let jobs = dag.schedule_timed([3, 2, 4], 2).events()
  let bad_duration = jobs.copy()
  bad_duration[0] = { ..bad_duration[0], finish: 4L, }
  let duplicate = jobs.copy()
  duplicate[2] = jobs[0]
  let bad_worker = jobs.copy()
  bad_worker[0] = { ..jobs[0], worker: 2, }
  let overlap = jobs.copy()
  overlap[1] = { ..jobs[1], worker: jobs[0].worker, start: 1L, finish: 3L, }
  for claim in [bad_duration, duplicate, bad_worker, overlap, []] {
    assert_true(
      try {
        ignore(dag.verify_timing([3, 2, 4], 2, claim[:]))
        false
      } catch {
        _ => true
      },
    )
  }
  assert_true(
    try {
      ignore(dag.schedule_timed([3, 2], 2))
      false
    } catch {
      _ => true
    },
  )
  assert_true(
    try {
      ignore(dag.schedule_timed([-1, 2, 4], 2))
      false
    } catch {
      _ => true
    },
  )
  assert_true(
    try {
      ignore(dag.schedule_timed([3, 2, 4], 0))
      false
    } catch {
      _ => true
    },
  )
  assert_true(
    try {
      ignore(dag.schedule_timed([3, 2, 4], 2, max_checks=5L))
      false
    } catch {
      _ => true
    },
  )
}

///|
test "token and free slot dependencies wait for predecessor completion" {
  let d = Draft::new()
  ignore(d.actor("producer"))
  ignore(d.actor("consumer"))
  ignore(d.sdf(0, 1, 2, 3, capacity=4))
  let plan = d.freeze().verify([0, 0, 1, 0, 1])
  let dag = plan.event_dag()
  let timing = dag.schedule_timed([2, 2, 3, 2, 3], 2)
  assert_eq(timing.makespan(), 12L)
  assert_eq(timing.lower_bound(), 12L)
  assert_true(timing.proven_optimal())
  let entries = timing.events()
  entries[3] = { ..entries[3], start: 4L, finish: 6L, }
  assert_true(
    try {
      ignore(dag.verify_timing([2, 2, 3, 2, 3], 2, entries[:]))
      false
    } catch {
      InvalidTiming(3, "predecessor has not finished") => true
      _ => false
    },
  )
  assert_eq(timing.execution_plan().order(), plan.order())
}

///|
test "zero duration empty schedules and immutable claim snapshots remain valid" {
  let draft = Draft::new()
  let empty = draft.freeze().verify([]).event_dag()
  assert_eq(empty.schedule_timed([], 1, max_checks=0L).makespan(), 0L)
  assert_eq(empty.verify_timing([], 1, []).execution_plan().size(), 0)
  let dag = independent_timing_fixture()
  let timing = dag.schedule_timed([0, 0, 0], 1)
  assert_true(timing.proven_optimal())
  let jobs = timing.events()
  jobs[0] = { ..jobs[0], start: 1L, finish: 1L, }
  assert_eq(timing.events()[0].start, 0L)
  assert_eq(dag.verify_timing([0, 0, 0], 1, jobs[:]).makespan(), 1L)
}

///|
test "timed CSDF schedules replay and satisfy independent duration overlap checks" {
  let mut count = 0
  for seed in 1..<121 {
    guard small_cycle(seed.reinterpret_as_uint() * 881441U).compile()
      is Scheduled(plan) else {
      continue
    }
    let dag = plan.pin_peaks().event_dag()
    let costs = Array::makei(dag.size(), i => (i + seed) % 5)
    for workers in 1..<4 {
      let timing = dag.schedule_timed(costs[:], workers)
      let jobs = timing.events()
      assert_true(timing.lower_bound() <= timing.makespan())
      for a in jobs {
        assert_eq(a.finish - a.start, costs[a.event].to_int64())
        for b in jobs {
          if a.event != b.event &&
            a.worker == b.worker &&
            a.finish > a.start &&
            b.finish > b.start {
            assert_true(a.finish <= b.start || b.finish <= a.start)
          }
        }
        for dependency in dag.predecessors(a.event).unwrap() {
          assert_true(jobs[dependency.previous].finish <= a.start)
        }
      }
      ignore(dag.verify_timing(costs[:], workers, jobs[:]))
      let replay = timing.execution_plan()
      assert_eq(replay.capacities(), plan.peaks())
      assert_eq(replay.repetition().cycles(), plan.repetition().cycles())
      count += 1
    }
  }
  assert_true(count > 60)
}
