///|
#derive(Debug, Eq)
pub suberror ObstructionError {
  PrefixTooLong(Int32, Int32)
  PrefixCanContinue(Int32)
  PrefixIsComplete
}

///|
pub extend ObstructionError with @debug.Debug::{to_repr}

///|
pub extend ObstructionError with Eq::{equal, not_equal}

///|
/// Verify a reported dead-end independently of the ready queue.
pub fn Graph::verify_stall(
  self : Graph,
  prefix : ArrayView[Int32],
  capacities? : ArrayView[Int32],
  max_firings~ : Int32 = 100000,
) -> Stalled raise {
  let q = self.balance(max_firings~)
  if prefix.length() > q.total {
    raise PrefixTooLong(q.total, prefix.length())
  }
  let caps = match capacities {
    Some(caps) => self.read_caps(caps)
    None => self.configured_caps()
  }
  let state = Execution::new(self, q, caps)
  for step in 0..<prefix.length() {
    let actor = prefix[step]
    if actor < 0 || actor >= self.actor_count() || state.done(actor) {
      raise ActorOutOfPeriod(step, actor)
    }
    match state.blocked(actor) {
      Some(why) => raise BlockedStep(step, actor, why)
      None => state.fire(actor)
    }
  }
  if state.closed() {
    raise PrefixIsComplete
  }
  for actor in 0..<self.actor_count() {
    if !state.done(actor) && state.blocked(actor) is None {
      raise PrefixCanContinue(actor)
    }
  }
  state.stalled(prefix.to_owned())
}
