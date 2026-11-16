///|
pub struct Plan {
  priv graph : Graph
  priv repetition : Repetition
  priv order : Array[Int32]
  priv peaks : Array[Int32]
  priv caps : FixedArray[Int32]
}

///|
pub fn Plan::size(self : Plan) -> Int32 {
  self.order.length()
}

///|
pub fn Plan::order(self : Plan) -> Array[Int32] {
  self.order.copy()
}

///|
pub fn Plan::actor_at(self : Plan, step : Int32) -> Int32? {
  self.order.get(step)
}

///|
pub fn Plan::repetition(self : Plan) -> Repetition {
  self.repetition
}

///|
pub fn Plan::peaks(self : Plan) -> Array[Int32] {
  self.peaks.copy()
}

///|
pub fn Plan::capacities(self : Plan) -> Array[Int32] {
  Array::makei(self.caps.length(), i => self.caps[i])
}

///|
fn Execution::plan(self : Execution, order : Array[Int32]) -> Plan {
  {
    graph: self.graph,
    repetition: self.repetition,
    order,
    peaks: Array::makei(self.peaks.length(), i => self.peaks[i]),
    caps: self.caps,
  }
}

///|
#derive(Debug, Eq)
pub suberror PlanError {
  WrongPeriodLength(Int32, Int32)
  ActorOutOfPeriod(Int32, Int32)
  BlockedStep(Int32, Int32, Block)
  PeriodNotClosed
}

///|
pub extend PlanError with @debug.Debug::{to_repr}

///|
pub extend PlanError with Eq::{equal, not_equal}

///|
fn Graph::replay(
  self : Graph,
  repetition : Repetition,
  order : ArrayView[Int32],
  caps : FixedArray[Int32],
) -> Plan raise PlanError {
  if order.length() != repetition.total {
    raise WrongPeriodLength(repetition.total, order.length())
  }
  let state = Execution::new(self, repetition, caps)
  for i in 0..<order.length() {
    let actor = order[i]
    if actor < 0 || actor >= self.actor_count() || state.done(actor) {
      raise ActorOutOfPeriod(i, actor)
    }
    match state.blocked(actor) {
      Some(reason) => raise BlockedStep(i, actor, reason)
      None => state.fire(actor)
    }
  }
  if !state.closed() {
    raise PeriodNotClosed
  }
  state.plan(order.to_owned())
}

///|
/// Independently check a supplied firing order against the declared limits.
pub fn Graph::verify(
  self : Graph,
  order : ArrayView[Int32],
  max_firings~ : Int32 = 100000,
) -> Plan raise {
  self.replay(self.balance(max_firings~), order, self.configured_caps())
}
