///|
#derive(Eq, Debug)
pub(all) enum DependencyKind {
  ActorOrder
  TokenAvailable(Int32)
  SlotAvailable(Int32)
}

///|
pub extend DependencyKind with Eq::{equal, not_equal}

///|
pub extend DependencyKind with @debug.Debug::{to_repr}

///|
#derive(Eq, Debug)
pub(all) struct Dependency {
  previous : Int32
  kind : DependencyKind
}

///|
pub extend Dependency with Eq::{equal, not_equal}

///|
pub extend Dependency with @debug.Debug::{to_repr}

///|
#derive(Eq, Debug)
pub suberror EventError {
  EventLimit(Int64, Int32)
  InvalidEventOrder(Int32, Int32)
  MissingPredecessor(Int32, Int32)
  InvalidCost(Int32, Int32)
}

///|
pub extend EventError with Eq::{equal, not_equal}

///|
pub extend EventError with @debug.Debug::{to_repr}

///|
pub struct EventDag {
  priv plan : Plan
  priv edges : FixedArray[Array[Dependency]]
}

///|
pub fn EventDag::size(self : EventDag) -> Int32 {
  self.plan.size()
}

///|
pub fn EventDag::predecessors(
  self : EventDag,
  step : Int32,
) -> Array[Dependency]? {
  if step < 0 || step >= self.size() {
    None
  } else {
    Some(self.edges[step].copy())
  }
}

///|
/// Derive token, free-slot and actor-order precedence for one period.
/// Any topological order of the result respects the original capacities.
pub fn Plan::event_dag(
  self : Plan,
  max_incidence~ : Int32 = 500000,
) -> EventDag raise EventError {
  let graph = self.graph
  let mut needed = self.size().to_int64()
  for actor in 0..<graph.actor_count() {
    let degree = graph.incoming[actor].length() + graph.outgoing[actor].length()
    needed += self.repetition.firings[actor].to_int64() * degree.to_int64()
  }
  if max_incidence < 0 ||
    max_incidence > 2000000 ||
    needed > max_incidence.to_int64() {
    raise EventLimit(needed, max_incidence)
  }
  let num = graph.channel_count()
  let producer = FixedArray::makei(num, _ => BoundaryHistory::new())
  let consumer = FixedArray::makei(num, _ => BoundaryHistory::new())
  let writes = FixedArray::make(num, 0L)
  let reads = FixedArray::make(num, 0L)
  let previous = FixedArray::make(graph.actor_count(), -1)
  let phase = FixedArray::make(graph.actor_count(), 0)
  let edges = FixedArray::makei(self.size(), _ => [])
  for step in 0..<self.size() {
    let actor = self.order[step]
    let cycle = phase[actor]
    let dep = edges[step]
    if previous[actor] >= 0 {
      dep.push({ previous: previous[actor], kind: ActorOrder, })
    }
    previous[actor] = step
    for id in graph.incoming[actor] {
      let e = graph.channels[id]
      let c = e.consumed[cycle]
      if c == 0 || e.source == actor {
        continue
      }
      reads[id] += c.to_int64()
      let required = reads[id] - e.initial.to_int64()
      if required > 0 {
        dep.push({
          previous: producer[id].arrival(required),
          kind: TokenAvailable(id),
        })
      }
      consumer[id].record(reads[id], step)
    }
    for id in graph.outgoing[actor] {
      let e = graph.channels[id]
      let p = e.produced[cycle]
      if p == 0 || e.target == actor {
        continue
      }
      writes[id] += p.to_int64()
      let required = writes[id] +
        e.initial.to_int64() -
        self.caps[id].to_int64()
      if required > 0 {
        dep.push({
          previous: consumer[id].arrival(required),
          kind: SlotAvailable(id),
        })
      }
      producer[id].record(writes[id], step)
    }
    phase[actor] = (cycle + 1) % graph.actors[actor].phases
  }
  { plan: self, edges, }
}
