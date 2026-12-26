///|
/// Exact feasibility for a fixed pool when the bounded search finishes.
/// The count is the number of visited partial schedules including the root.
pub(all) enum DeadlineSearch {
  Feasible(TimedPlan, Int32)
  Infeasible(Int32)
  Inconclusive(Int32)
}

///|
/// Try all topological orders and worker assignments for at most 16 events.
/// Given a worker order, starting each job as early as allowed cannot make
/// its successors later. A worker with the same free time is interchangeable.
/// Zero-duration events require no worker interval.
pub fn EventDag::search_deadline(
  self : EventDag,
  costs : ArrayView[Int32],
  deadline : Int64,
  workers : Int32,
  max_states~ : Int32 = 100000,
) -> DeadlineSearch raise {
  self.timing_inputs(costs, workers)
  if deadline < 0L {
    raise InvalidDeadline(deadline)
  }
  if max_states < 0 || max_states > 1000000 {
    raise TimingBudget(max_states.to_int64(), 1000000L)
  }
  if self.timing_bound(costs, workers) > deadline {
    return Infeasible(0)
  }
  let n = self.size()
  if n > 16 || max_states == 0 {
    return Inconclusive(0)
  }
  let pool = workers.min(n)
  let free = FixedArray::make(pool, 0L)
  let finish = FixedArray::make(n, -1L)
  let current : Array[TimedEvent] = []
  // Several channels can impose the same precedence. Collapse those edges
  // once so each state visits at most n distinct predecessors per job.
  let dependencies = Array::makei(n, i => {
    let seen = FixedArray::make(n, false)
    let ids = []
    for edge in self.edges[i] {
      if !seen[edge.previous] {
        seen[edge.previous] = true
        ids.push(edge.previous)
      }
    }
    ids
  })
  let mut visited = 0
  let mut cut = false
  fn visit() -> Bool {
    if visited >= max_states {
      cut = true
      return false
    }
    visited += 1
    if current.length() == n {
      return true
    }
    for event in 0..<n {
      if finish[event] >= 0L {
        continue
      }
      let mut ready = 0L
      for prev in dependencies[event] {
        if finish[prev] < 0L {
          ready = -1L
          break
        }
        ready = ready.max(finish[prev])
      }
      if ready < 0L {
        continue
      }
      let duration = costs[event].to_int64()
      if ready + duration > deadline {
        return false
      }
      for worker in 0..<pool {
        let old = free[worker]
        let mut duplicate = false
        for i in 0..<worker {
          if free[i] == old {
            duplicate = true
            break
          }
        }
        if duplicate {
          continue
        }
        let start = if duration == 0L { ready } else { ready.max(old) }
        let end = start + duration
        if end > deadline {
          continue
        }
        current.push({ event, worker, start, finish: end, })
        finish[event] = end
        if duration > 0L {
          free[worker] = end
        }
        if visit() {
          return true
        }
        free[worker] = old
        finish[event] = -1L
        ignore(current.pop())
        if cut {
          return false
        }
        if duration == 0L {
          break
        }
      }
    }
    false
  }
  if visit() {
    Feasible(self.verify_timing(costs, workers, current[:]), visited)
  } else if cut {
    Inconclusive(visited)
  } else {
    Infeasible(visited)
  }
}
