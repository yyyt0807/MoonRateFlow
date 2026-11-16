///|
/// Replay a topological permutation of event IDs. Event IDs are the
/// original plan offsets, not actor IDs.
pub fn EventDag::reorder(
  self : EventDag,
  events : ArrayView[Int32],
) -> Plan raise {
  if events.length() != self.size() {
    raise WrongPeriodLength(self.size(), events.length())
  }
  let seen = FixedArray::make(self.size(), false)
  let order = Array(capacity=self.size())
  for i in 0..<events.length() {
    let event = events[i]
    if event < 0 || event >= self.size() || seen[event] {
      raise InvalidEventOrder(i, event)
    }
    for predecessor in self.edges[event] {
      if !seen[predecessor.previous] {
        raise MissingPredecessor(event, predecessor.previous)
      }
    }
    seen[event] = true
    order.push(self.plan.order[event])
  }
  let plan = self.plan
  plan.graph.replay(plan.repetition, order[:], plan.caps)
}

///|
pub fn EventDag::waves(self : EventDag) -> Array[Array[Int32]] {
  let level = FixedArray::make(self.size(), 0)
  let waves : Array[Array[Int32]] = []
  for id in 0..<self.size() {
    let mut l = 0
    for p in self.edges[id] {
      if level[p.previous] + 1 > l {
        l = level[p.previous] + 1
      }
    }
    level[id] = l
    if l == waves.length() {
      waves.push([])
    }
    waves[l].push(id)
  }
  waves
}
