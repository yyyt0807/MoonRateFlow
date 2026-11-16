///|
#derive(Debug, Eq)
pub(all) enum Block {
  NeedInput(Int32, Int32, Int32)
  NeedSpace(Int32, Int32, Int32)
}

///|
pub extend Block with @debug.Debug::{to_repr}

///|
pub extend Block with Eq::{equal, not_equal}

///|
priv struct Execution {
  graph : Graph
  repetition : Repetition
  caps : FixedArray[Int32]
  used : FixedArray[Int32]
  peaks : FixedArray[Int32]
  fired : FixedArray[Int32]
}

///|
fn Execution::new(
  graph : Graph,
  repetition : Repetition,
  caps : FixedArray[Int32],
) -> Execution {
  let used = FixedArray::makei(graph.channel_count(), i => {
    graph.channels[i].initial
  })
  {
    graph,
    repetition,
    caps,
    used,
    peaks: FixedArray::makei(graph.channel_count(), i => used[i]),
    fired: FixedArray::make(graph.actor_count(), 0),
  }
}

///|
fn Graph::configured_caps(self : Graph) -> FixedArray[Int32] {
  FixedArray::makei(self.channel_count(), i => self.channels[i].capacity)
}

///|
fn Execution::done(self : Execution, actor : Int32) -> Bool {
  self.fired[actor] == self.repetition.firings[actor]
}

///|
fn Execution::phase(self : Execution, actor : Int32) -> Int32 {
  self.fired[actor] % self.graph.actors[actor].phases
}

///|
fn Execution::blocked(self : Execution, actor : Int32) -> Block? {
  let p = self.phase(actor)
  let graph = self.graph
  for ch in graph.incoming[actor] {
    let n = graph.channels[ch].consumed[p]
    if self.used[ch] < n {
      return Some(NeedInput(ch, n, self.used[ch]))
    }
  }
  for ch in graph.outgoing[actor] {
    let e = graph.channels[ch]
    let old = self.used[ch] -
      (if e.target == actor { e.consumed[p] } else { 0 })
    if old + e.produced[p] > self.caps[ch] {
      return Some(NeedSpace(ch, e.produced[p], self.caps[ch] - old))
    }
  }
  None
}

///|
fn Execution::fire(self : Execution, actor : Int32) -> Unit {
  let p = self.phase(actor)
  for ch in self.graph.incoming[actor] {
    self.used[ch] -= self.graph.channels[ch].consumed[p]
  }
  for ch in self.graph.outgoing[actor] {
    self.used[ch] += self.graph.channels[ch].produced[p]
    if self.used[ch] > self.peaks[ch] {
      self.peaks[ch] = self.used[ch]
    }
  }
  self.fired[actor] += 1
}

///|
fn Execution::closed(self : Execution) -> Bool {
  for i in 0..<self.graph.actor_count() {
    if !self.done(i) {
      return false
    }
  }
  for i in 0..<self.graph.channel_count() {
    if self.used[i] != self.graph.channels[i].initial {
      return false
    }
  }
  true
}
