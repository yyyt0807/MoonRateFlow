///|
/// The worker minimum is certified only when every smaller pool is
/// excluded by a lower bound. A failed heuristic is inconclusive.
pub(all) enum DeadlineResult {
  Meets(TimedPlan, Bool)
  DeadlineImpossible(Int64)
  Undecided(Int32)
}

///|
// rank(e) = duration(e) + max(rank(successors)). A predecessor has
// at least its successor's rank, and a smaller ID in the equal case.
fn EventDag::priorities(
  self : EventDag,
  costs : ArrayView[Int32],
) -> Array[Int32] {
  let tails = FixedArray::make(self.size(), 0L)
  for i = self.size() - 1; i >= 0; i = i - 1 {
    tails[i] += costs[i].to_int64()
    for edge in self.edges[i] {
      tails[edge.previous] = tails[edge.previous].max(tails[i])
    }
  }
  let order = Array::makei(self.size(), i => i)
  order.sort_by((a, b) => {
    let by_tail = tails[b].compare(tails[a])
    if by_tail == 0 {
      a.compare(b)
    } else {
      by_tail
    }
  })
  order
}

///|
/// Dispatch in descending remaining critical-path length, ties by ID.
/// This is another heuristic, not guaranteed to dominate ID order.
pub fn EventDag::schedule_priority(
  self : EventDag,
  costs : ArrayView[Int32],
  workers : Int32,
  max_checks~ : Int64 = 10000000L,
) -> TimedPlan raise {
  self.timing_inputs(costs, workers)
  let needed = self.size().to_int64() * workers.to_int64()
  if max_checks < 0L || max_checks > 100000000L || needed > max_checks {
    raise TimingBudget(needed, max_checks)
  }
  self.place(
    costs,
    workers,
    self.priorities(costs)[:],
    self.timing_bound(costs, workers),
  )
}

///|
/// Try both policies in increasing worker counts. The cumulative trial
/// budget charges edge visits plus event/worker checks for each policy.
/// Undecided reports the number of fully explored candidate pool sizes.
pub fn EventDag::fit_deadline(
  self : EventDag,
  costs : ArrayView[Int32],
  deadline : Int64,
  max_workers : Int32,
  max_checks~ : Int64 = 10000000L,
) -> DeadlineResult raise {
  self.timing_inputs(costs, max_workers)
  if deadline < 0L {
    raise InvalidDeadline(deadline)
  }
  if max_checks < 0L || max_checks > 100000000L {
    raise TimingBudget(0L, max_checks)
  }
  let mut total = 0L
  let mut edges = 0L
  for i, cost in costs {
    total += cost.to_int64()
    edges += self.edges[i].length().to_int64()
  }
  let critical = self.critical(costs).cost
  let lower = fn(w : Int32) {
    critical.max((total + w.to_int64() - 1L) / w.to_int64())
  }
  let bound = lower(max_workers)
  if bound > deadline {
    return DeadlineImpossible(bound)
  }
  let mut remaining = max_checks
  let mut tried = 0
  let order = Array::makei(self.size(), i => i)
  let ranked = self.priorities(costs)
  for w in 1..<(max_workers + 1) {
    let lb = lower(w)
    if lb > deadline {
      continue
    }
    let charge = self.size().to_int64() * w.to_int64() + edges
    for ids in [ranked, order] {
      if remaining < charge {
        return Undecided(tried)
      }
      remaining -= charge
      let plan = self.place(costs, w, ids[:], lb)
      if plan.makespan() <= deadline {
        return Meets(plan, tried == 0)
      }
    }
    tried += 1
  }
  Undecided(tried)
}

///|
/// Per-event delay room with the existing positive-duration worker order
/// fixed. Moving a job may require delaying its successors as well.
pub fn TimedPlan::slack(
  self : TimedPlan,
  deadline : Int64,
) -> Array[Int64] raise TimingError {
  if deadline < self.span {
    raise InvalidDeadline(deadline)
  }
  let latest_finish = FixedArray::make(self.entries.length(), deadline)
  let next_start = FixedArray::make(self.workers, deadline)
  let margins = Array::make(self.entries.length(), 0L)
  let jobs = self.chronological()
  for i = jobs.length() - 1; i >= 0; i = i - 1 {
    let job = jobs[i]
    let duration = job.finish - job.start
    let limit = latest_finish[job.event]
    let latest = if duration == 0L {
      limit
    } else {
      let at = limit.min(next_start[job.worker]) - duration
      next_start[job.worker] = at
      at
    }
    margins[job.event] = latest - job.start
    for dep in self.dag.edges[job.event] {
      latest_finish[dep.previous] = latest_finish[dep.previous].min(latest)
    }
  }
  margins
}
