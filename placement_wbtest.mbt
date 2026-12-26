///|
fn merge_graph(limit : Int32, name : String) -> Graph raise {
  let d = Draft::new()
  for actor in [name, "b", "sum"] {
    ignore(d.actor(actor))
  }
  ignore(d.sdf(0, 2, 1, 1, capacity=limit))
  ignore(d.sdf(1, 2, 1, 1, capacity=limit))
  d.freeze()
}

///|
test "packed FIFO budget includes padding but excludes unused declared capacity" {
  let plan = merge_graph(6, "a").verify([0, 1, 2])
  let layout = plan.buffer_layout([3, 8], [1, 8], max_bytes=16L)
  assert_eq(layout.offsets, [0L, 8L])
  assert_eq(layout.bytes, 16L)
  assert_eq(layout.base_alignment, 8)
  assert_true(
    try {
      ignore(plan.buffer_layout([3, 8], [1, 8], max_bytes=15L))
      false
    } catch {
      ArenaTooSmall(16L, 15L) => true
      _ => false
    },
  )
  for (stride, alignment) in [(0, 1), (1, 0), (6, 3), (6, 4), (-1, 1)] {
    assert_true(
      try {
        ignore(plan.buffer_layout([stride, 8], [alignment, 8]))
        false
      } catch {
        InvalidSlot(0, _, _) => true
        _ => false
      },
    )
  }
  assert_eq(
    plan.buffer_layout([2147483647, 2147483647], [1, 1]).bytes,
    4294967294L,
  )
  assert_eq(
    Draft::new().freeze().verify([]).buffer_layout([], [], max_bytes=0L).bytes,
    0L,
  )
}

///|
test "resume on reordered prefix after crossing a period without replaying side effects" {
  let plan = merge_graph(2, "a").verify([0, 1, 2])
  let other = merge_graph(1, "a").verify([1, 0, 2])
  let m : Machine[Int32] = Machine::new(plan, [[], []])
  let sums = []
  let handlers : Array[Handler[Int32]] = [
    (_, _) => Ok([[7]]),
    (_, _) => Ok([[8]]),
    (_, input) => {
      sums.push(input[0][0] + input[1][0])
      Ok([])
    },
  ]
  ignore(m.run(handlers[:], 4))
  assert_eq(m.checkpoint().steps_to_resume(other), 1)
  assert_true(
    try {
      ignore(m.checkpoint().resume_on(other))
      false
    } catch {
      InvalidCheckpoint => true
      _ => false
    },
  )
  ignore(m.run(handlers[:], 1))
  let saved = m.checkpoint()
  assert_eq(saved.steps_to_resume(other), 0)
  assert_true(
    try {
      ignore(saved.resume_on(other, max_tokens=1))
      false
    } catch {
      BufferBudgetExceeded(2L, 1) => true
      _ => false
    },
  )
  let renamed = merge_graph(1, "changed").verify([1, 0, 2])
  assert_true(
    try {
      ignore(saved.resume_on(renamed))
      false
    } catch {
      InvalidCheckpoint => true
      _ => false
    },
  )
  let switched = saved.resume_on(other, max_tokens=2)
  assert_eq(switched.periods(), 1UL)
  assert_eq(switched.run_period(handlers[:]), 1)
  assert_eq(switched.periods(), 2UL)
  assert_eq(sums, [15, 15])
  assert_eq(m.contents(0), [7])
  assert_eq(m.position(), 2)
}

///|
test "equal empty buffers cannot authorize an unexecuted zero-rate phase" {
  let d = Draft::new()
  ignore(d.actor("a", phases=2))
  ignore(d.actor("b", phases=2))
  ignore(d.channel(0, 1, [0, 1], [0, 1]))
  let g = d.freeze()
  let p = g.verify([0, 1, 0, 1])
  let q = g.verify([1, 0, 0, 1])
  let m : Machine[Int32] = p.restore_at(1, 3UL, [[]])
  assert_eq(m.checkpoint().steps_to_resume(q), 1)
  assert_true(
    try {
      ignore(m.checkpoint().resume_on(q))
      false
    } catch {
      InvalidCheckpoint => true
      _ => false
    },
  )
  let ok : Machine[Int32] = p.restore_at(2, 3UL, [[]])
  assert_eq(ok.checkpoint().resume_on(q).next().unwrap().phase(), 1)
}

///|
test "a handoff may need a full wrap, but must not promise a counter overflow" {
  let d = Draft::new()
  for name in ["a", "b", "c"] {
    ignore(d.actor(name))
  }
  let g = d.freeze()
  let p = g.verify([0, 1, 2])
  let q = g.verify([2, 0, 1])
  let m : Machine[Int32] = p.restore_at(1, 7UL, [])
  let pending = m.checkpoint().steps_to_resume(q)
  assert_eq(pending, 2)
  let log = []
  let handlers : Array[Handler[Int32]] = Array::make(3, (f, _) => {
    log.push(f.actor())
    Ok([])
  })
  ignore(m.run(handlers[:], pending))
  let switched = m.checkpoint().resume_on(q)
  assert_eq(switched.periods(), 8UL)
  ignore(switched.run_period(handlers[:]))
  assert_eq(log, [1, 2, 2, 0, 1])
  let last : Machine[Int32] = p.restore_at(1, 0xffff_ffff_ffff_ffffUL, [])
  assert_true(
    try {
      ignore(last.checkpoint().steps_to_resume(q))
      false
    } catch {
      PeriodCounterOverflow => true
      _ => false
    },
  )
  assert_eq(last.checkpoint().steps_to_resume(p), 0)
  assert_true(
    try {
      ignore(
        last.checkpoint().steps_to_resume(merge_graph(1, "a").verify([0, 1, 2])),
      )
      false
    } catch {
      InvalidCheckpoint => true
      _ => false
    },
  )
}
