///|
#derive(Eq, Debug)
pub(all) struct CriticalPath {
  cost : Int64
  events : Array[Int32]
}

///|
pub extend CriticalPath with Eq::{equal, not_equal}

///|
pub extend CriticalPath with @debug.Debug::{to_repr}

///|
/// Longest event chain under caller-supplied nonnegative costs.
/// It is a lower bound for parallel makespan, independent of worker count.
pub fn EventDag::critical(
  self : EventDag,
  cost : ArrayView[Int32],
) -> CriticalPath raise {
  let n = self.size()
  if cost.length() != n {
    raise WrongPeriodLength(n, cost.length())
  }
  let scores = FixedArray::make(n, 0L)
  let parents = FixedArray::make(n, -1)
  let mut best = -1
  for i in 0..<n {
    if cost[i] < 0 {
      raise InvalidCost(i, cost[i])
    }
    let mut prior = 0L
    for edge in self.edges[i] {
      let p = edge.previous
      if scores[p] > prior ||
        (scores[p] == prior && (parents[i] == -1 || p < parents[i])) {
        prior = scores[p]
        parents[i] = p
      }
    }
    scores[i] = prior + cost[i].to_int64()
    if best < 0 || scores[i] > scores[best] {
      best = i
    }
  }
  if best < 0 {
    return { cost: 0, events: [], }
  }
  let events = []
  let mut i = best
  while i >= 0 {
    events.push(i)
    i = parents[i]
  }
  events.rev_in_place()
  { cost: scores[best], events, }
}
