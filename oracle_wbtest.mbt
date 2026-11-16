///|
fn reference_order(g : Graph, limits : Array[Int32]) -> Bool {
  // Fixtures have three actors with equal two-phase totals. Enumerate
  // all 90 interleavings, tracking marking changes independently.
  fn visit(done : Array[Int32], used : Array[Int32], left : Int32) -> Bool {
    if left == 0 {
      return true
    }
    for actor in 0..<3 {
      let phase = done[actor]
      if phase == 2 {
        continue
      }
      let changed = used.copy()
      let mut okay = true
      for ch in 0..<g.channel_count() {
        let e = g.channels[ch]
        if actor == e.target {
          changed[ch] -= e.consumed[phase]
          if changed[ch] < 0 {
            okay = false
            break
          }
        }
        if actor == e.source {
          changed[ch] += e.produced[phase]
          if changed[ch] > limits[ch] {
            okay = false
            break
          }
        }
      }
      if okay {
        done[actor] += 1
        let found = visit(done, changed, left - 1)
        done[actor] -= 1
        if found {
          return true
        }
      }
    }
    false
  }
  visit(
    [0, 0, 0],
    Array::makei(g.channel_count(), i => g.channels[i].initial),
    6,
  )
}

///|
fn variation(seed : UInt32) -> UInt32 {
  let u = seed ^ (seed << 13)
  let v = u ^ (u >> 17)
  v ^ (v << 5)
}

///|
fn small_cycle(seed : UInt32) -> Graph raise {
  let d = Draft::new()
  for _ in 0..<3 {
    ignore(d.actor("phase", phases=2))
  }
  let mut entropy = seed
  for channel in 0..<3 {
    entropy = variation(entropy)
    let out = (entropy % 3U).reinterpret_as_int()
    let input = ((entropy >> 5) % 3U).reinterpret_as_int()
    let delay = ((entropy >> 10) % 3U).reinterpret_as_int()
    let from = if entropy % 5U == 0 { (channel + 1) % 3 } else { channel }
    ignore(
      d.channel(
        from,
        (channel + 1) % 3,
        [out, 2 - out],
        [input, 2 - input],
        initial=delay,
        capacity=4,
      ),
    )
  }
  d.freeze()
}

///|
test "worklist matches exhaustive bounded CSDF schedule enumeration" {
  for i in 1..<181 {
    let g = small_cycle(i.reinterpret_as_uint() * 987643U)
    for cap in 2..<5 {
      let limits = [cap, cap, cap]
      let enumerated = reference_order(g, limits)
      match g.compile_with_limits(limits[:]) {
        Scheduled(plan) => {
          assert_true(enumerated)
          assert_eq(
            g.verify_with_limits(plan.order()[:], limits[:]).peaks(),
            plan.peaks(),
          )
        }
        Blocked(stall) => {
          assert_false(enumerated)
          assert_eq(
            g.verify_stall(stall.prefix()[:], capacities=limits[:]).reasons(),
            stall.reasons(),
          )
        }
      }
    }
  }
}

///|
test "obstruction-guided total search matches explicit capacity enumeration" {
  for i in 1..<81 {
    let g = small_cycle(i.reinterpret_as_uint() * 292093U)
    let lows = g.capacity_lower_bounds()
    let mut best = 13
    for a in lows[0]..<5 {
      for b in lows[1]..<5 {
        for c in lows[2]..<5 {
          if a + b + c < best && reference_order(g, [a, b, c]) {
            best = a + b + c
          }
        }
      }
    }
    if best < 13 {
      guard g.fit_budget(12L, max_states=128) is Optimal(plan, _) else {
        fail("oracle found a solution")
      }
      assert_eq(plan.total_buffer_tokens(), best.to_int64())
      assert_true(
        g.fit_budget((best - 1).to_int64(), max_states=128)
        is BudgetImpossible(_),
      )
    } else {
      assert_true(g.fit_budget(12L, max_states=128) is BudgetImpossible(_))
    }
  }
}
