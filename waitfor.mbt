///|
#derive(Eq, Debug)
pub(all) struct WaitEdge {
  actor : Int32
  peer : Int32
  reason : Block
}

///|
pub extend WaitEdge with Eq::{equal, not_equal}

///|
pub extend WaitEdge with @debug.Debug::{to_repr}

///|
#derive(Eq, Debug)
pub(all) struct WaitReport {
  edges : Array[WaitEdge]
  cycles : Array[Array[Int32]]
  completed_peers : Array[Int32]
}

///|
pub extend WaitReport with Eq::{equal, not_equal}

///|
pub extend WaitReport with @debug.Debug::{to_repr}

///|
/// Independently replay a stalled prefix and trace its selected blockers
/// to an actor that already finished or to a wait cycle.
pub fn Graph::explain_wait(
  self : Graph,
  prefix : ArrayView[Int32],
  capacities? : ArrayView[Int32],
  max_firings~ : Int32 = 100000,
) -> WaitReport raise {
  let stall = self.verify_stall(prefix, capacities?, max_firings~)
  let next = FixedArray::make(self.actor_count(), -1)
  let edges = []
  for (actor, reason) in stall.reasons {
    let peer = match reason {
      NeedInput(id, _, _) => self.channels[id].source
      NeedSpace(id, _, _) => self.channels[id].target
    }
    next[actor] = peer
    edges.push({ actor, peer, reason, })
  }
  let cycles = []
  let completed_peers = []
  let marked = FixedArray::make(self.actor_count(), -1)
  let distance = FixedArray::make(self.actor_count(), 0)
  let reported = FixedArray::make(self.actor_count(), false)
  for actor in 0..<next.length() {
    if next[actor] < 0 || marked[actor] >= 0 {
      continue
    }
    let path = []
    let mut at = actor
    while next[at] >= 0 && marked[at] < 0 {
      marked[at] = actor
      distance[at] = path.length()
      path.push(at)
      at = next[at]
    }
    if next[at] < 0 {
      if !reported[at] {
        reported[at] = true
        completed_peers.push(at)
      }
    } else if marked[at] == actor {
      cycles.push(path[distance[at]:].to_owned())
    }
  }
  completed_peers.sort()
  { edges, cycles, completed_peers, }
}
