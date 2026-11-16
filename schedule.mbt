///|
pub struct Stalled {
  priv prefix : Array[Int32]
  priv reasons : Array[(Int32, Block)]
}

///|
pub fn Stalled::prefix(self : Stalled) -> Array[Int32] {
  self.prefix.copy()
}

///|
pub fn Stalled::reasons(self : Stalled) -> Array[(Int32, Block)] {
  self.reasons.copy()
}

///|
pub(all) enum Schedule {
  Scheduled(Plan)
  Blocked(Stalled)
}

///|
fn Execution::stalled(self : Execution, order : Array[Int32]) -> Stalled {
  let reasons = []
  for actor in 0..<self.graph.actor_count() {
    if self.done(actor) {
      continue
    }
    match self.blocked(actor) {
      Some(reason) => reasons.push((actor, reason))
      None => abort("enabled actor was not in worklist")
    }
  }
  { prefix: order, reasons, }
}

///|
fn Graph::schedule_counted(
  self : Graph,
  repetition : Repetition,
  caps : FixedArray[Int32],
) -> (Schedule, Int64) {
  let state = Execution::new(self, repetition, caps)
  let ready = Ready::new(self.actor_count())
  let watcher = FixedArray::make(self.actor_count(), -1)
  let mut checks = 0L
  let order = Array(capacity=repetition.total)
  for actor in 0..<self.actor_count() {
    ready.put(actor)
  }
  while ready.take() is Some(actor) {
    if state.done(actor) {
      continue
    }
    checks += 1
    match state.blocked(actor) {
      Some(NeedInput(id, _, _)) | Some(NeedSpace(id, _, _)) => {
        watcher[actor] = id
        continue
      }
      None => watcher[actor] = -1
    }
    state.fire(actor)
    order.push(actor)
    if !state.done(actor) {
      ready.put(actor)
    }
    for id in self.incoming[actor] {
      let peer = self.channels[id].source
      if watcher[peer] == id {
        ready.put(peer)
      }
    }
    for id in self.outgoing[actor] {
      let peer = self.channels[id].target
      if watcher[peer] == id {
        ready.put(peer)
      }
    }
  }
  if state.closed() {
    (Scheduled(state.plan(order)), checks)
  } else {
    (Blocked(state.stalled(order)), checks)
  }
}

///|
fn Graph::schedule_with(
  self : Graph,
  repetition : Repetition,
  caps : FixedArray[Int32],
) -> Schedule {
  self.schedule_counted(repetition, caps).0
}

///|
/// Find an executable period, or return a maximal legal prefix and blockers.
pub fn Graph::compile(
  self : Graph,
  max_firings~ : Int32 = 100000,
) -> Schedule raise {
  self.schedule_with(self.balance(max_firings~), self.configured_caps())
}
