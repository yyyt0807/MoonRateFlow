///|
#derive(Eq, Debug)
pub suberror TimingError {
  InvalidWorkers(Int32)
  TimingSize(Int32, Int32)
  TimingCost(Int32, Int32)
  TimingBudget(Int64, Int64)
  InvalidTiming(Int32, String)
  InvalidDeadline(Int64)
}

///|
pub extend TimingError with Eq::{equal, not_equal}

///|
pub extend TimingError with @debug.Debug::{to_repr}

///|
#derive(Eq, Debug)
pub(all) struct TimedEvent {
  event : Int32
  worker : Int32
  start : Int64
  finish : Int64
}

///|
pub extend TimedEvent with Eq::{equal, not_equal}

///|
pub extend TimedEvent with @debug.Debug::{to_repr}

///|
pub struct TimedPlan {
  priv dag : EventDag
  priv entries : Array[TimedEvent]
  priv workers : Int32
  priv span : Int64
  priv bound : Int64
}

///|
fn EventDag::timing_inputs(
  self : EventDag,
  costs : ArrayView[Int32],
  workers : Int32,
) -> Unit raise TimingError {
  if workers < 1 || workers > 1024 {
    raise InvalidWorkers(workers)
  }
  if costs.length() != self.size() {
    raise TimingSize(self.size(), costs.length())
  }
  // This cap also makes the sum of Int32 durations safely fit Int64.
  if self.size() > 1000000 {
    raise TimingBudget(self.size().to_int64(), 1000000L)
  }
  for event, cost in costs {
    if cost < 0 {
      raise TimingCost(event, cost)
    }
  }
}

///|
fn EventDag::timing_bound(
  self : EventDag,
  costs : ArrayView[Int32],
  workers : Int32,
) -> Int64 raise {
  let mut total = 0L
  for cost in costs {
    total += cost.to_int64()
  }
  let w = workers.to_int64()
  self.critical(costs).cost.max(
    total / w + (if total % w == 0L { 0L } else { 1L }),
  )
}

///|
/// Non-preemptive identical-worker list scheduling in event-ID order.
/// Precedence includes tokens, free slots and actor phase order. This is a
/// feasible heuristic. Lower-bound equality proves optimality only for this
/// fixed EventDag, not across every valid ordering of the original graph.
pub fn EventDag::schedule_timed(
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
    Array::makei(self.size(), i => i)[:],
    self.timing_bound(costs, workers),
  )
}

///|
// Both callers supply a topological permutation. Public entries always
// remain indexed by original event ID, even if dispatch order changes.
fn EventDag::place(
  self : EventDag,
  costs : ArrayView[Int32],
  workers : Int32,
  order : ArrayView[Int32],
  bound : Int64,
) -> TimedPlan {
  let available = FixedArray::make(workers, 0L)
  let finishes = FixedArray::make(self.size(), 0L)
  let entries : Array[TimedEvent] = Array::make(self.size(), {
    event: 0,
    worker: 0,
    start: 0L,
    finish: 0L,
  })
  let mut span = 0L
  for event in order {
    let mut ready = 0L
    for dependency in self.edges[event] {
      ready = ready.max(finishes[dependency.previous])
    }
    let mut worker = 0
    let mut start = ready
    if costs[event] > 0 {
      start = ready.max(available[0])
      for candidate in 1..<workers {
        let proposed = ready.max(available[candidate])
        if proposed < start {
          worker = candidate
          start = proposed
        }
      }
      available[worker] = start + costs[event].to_int64()
    }
    let finish = start + costs[event].to_int64()
    finishes[event] = finish
    span = span.max(finish)
    entries[event] = { event, worker, start, finish, }
  }
  { dag: self, entries, workers, span, bound, }
}

///|
/// Independently validate an external timing claim. Entries may be permuted;
/// event IDs must occur exactly once. Zero-duration jobs occupy no interval.
pub fn EventDag::verify_timing(
  self : EventDag,
  costs : ArrayView[Int32],
  workers : Int32,
  claim : ArrayView[TimedEvent],
) -> TimedPlan raise {
  self.timing_inputs(costs, workers)
  if claim.length() != self.size() {
    raise TimingSize(self.size(), claim.length())
  }
  let seen = FixedArray::make(self.size(), false)
  let entries = Array::make(self.size(), {
    event: 0,
    worker: 0,
    start: 0L,
    finish: 0L,
  })
  let per_worker = Array::makei(workers, _ => [])
  let mut span = 0L
  for entry in claim {
    let id = entry.event
    if id < 0 || id >= self.size() || seen[id] {
      raise InvalidTiming(id, "unknown or duplicate event")
    }
    if entry.worker < 0 || entry.worker >= workers {
      raise InvalidTiming(id, "worker outside range")
    }
    if entry.start < 0L ||
      entry.finish < entry.start ||
      entry.finish - entry.start != costs[id].to_int64() {
      raise InvalidTiming(id, "duration or time range")
    }
    seen[id] = true
    entries[id] = entry
    if entry.finish > entry.start {
      per_worker[entry.worker].push(entry)
    }
    span = span.max(entry.finish)
  }
  for event in 0..<self.size() {
    for dependency in self.edges[event] {
      if entries[dependency.previous].finish > entries[event].start {
        raise InvalidTiming(event, "predecessor has not finished")
      }
    }
  }
  for jobs in per_worker {
    jobs.sort_by((a, b) => {
      let order = a.start.compare(b.start)
      if order == 0 {
        a.event.compare(b.event)
      } else {
        order
      }
    })
    let mut finish = 0L
    for job in jobs {
      if job.start < finish {
        raise InvalidTiming(job.event, "worker intervals overlap")
      }
      finish = job.finish
    }
  }
  {
    dag: self,
    entries,
    workers,
    span,
    bound: self.timing_bound(costs, workers),
  }
}

///|
pub fn TimedPlan::events(self : TimedPlan) -> Array[TimedEvent] {
  self.entries.copy()
}

///|
pub fn TimedPlan::worker_count(self : TimedPlan) -> Int32 {
  self.workers
}

///|
pub fn TimedPlan::makespan(self : TimedPlan) -> Int64 {
  self.span
}

///|
pub fn TimedPlan::lower_bound(self : TimedPlan) -> Int64 {
  self.bound
}

///|
pub fn TimedPlan::proven_optimal(self : TimedPlan) -> Bool {
  self.span == self.bound
}

///|
/// A model deadline, not a real-time guarantee about callback or device costs.
pub fn TimedPlan::meets_deadline(
  self : TimedPlan,
  deadline : Int64,
) -> Bool raise TimingError {
  if deadline < 0L {
    raise InvalidDeadline(deadline)
  }
  self.span <= deadline
}

///|
// A same-time predecessor must be instantaneous and has a smaller ID.
fn TimedPlan::chronological(self : TimedPlan) -> Array[TimedEvent] {
  let entries = self.events()
  entries.sort_by((a, b) => {
    let order = a.start.compare(b.start)
    if order == 0 {
      a.event.compare(b.event)
    } else {
      order
    }
  })
  entries
}

///|
/// Replay sequentially, preserving causal order on equal start times.
pub fn TimedPlan::execution_plan(self : TimedPlan) -> Plan raise {
  self.dag.reorder(self.chronological().map(entry => entry.event)[:])
}
