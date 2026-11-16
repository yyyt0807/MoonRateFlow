///|
#derive(Eq, Debug)
pub(all) struct Run {
  actor : Int32
  length : Int32
}

///|
pub extend Run with Eq::{equal, not_equal}

///|
pub extend Run with @debug.Debug::{to_repr}

///|
pub fn Plan::runs(self : Plan) -> Array[Run] {
  let output = []
  let mut i = 0
  while i < self.size() {
    let actor = self.order[i]
    let mut end = i + 1
    while end < self.size() && self.order[end] == actor {
      end += 1
    }
    output.push({ actor, length: end - i, })
    i = end
  }
  output
}

///|
#derive(Eq, Debug)
pub suberror RunError {
  InvalidRun(Int32, Int32)
  TooManyRuns(Int32, Int32)
}

///|
pub extend RunError with Eq::{equal, not_equal}

///|
pub extend RunError with @debug.Debug::{to_repr}

///|
fn Graph::verify_runs_with(
  self : Graph,
  repetition : Repetition,
  runs : ArrayView[Run],
  capacity : FixedArray[Int32],
) -> Plan raise {
  if runs.length() > repetition.total {
    raise TooManyRuns(runs.length(), repetition.total)
  }
  let state = Execution::new(self, repetition, capacity)
  let order = Array(capacity=repetition.total)
  for j in 0..<runs.length() {
    let run = runs[j]
    if run.length < 1 || run.length > repetition.total - order.length() {
      raise InvalidRun(j, run.length)
    }
    let actor = run.actor
    if actor < 0 ||
      actor >= self.actor_count() ||
      run.length > repetition.firings[actor] - state.fired[actor] {
      raise ActorOutOfPeriod(order.length(), actor)
    }
    for _ in 0..<run.length {
      match state.blocked(actor) {
        Some(w) => raise BlockedStep(order.length(), actor, w)
        None => state.fire(actor)
      }
      order.push(actor)
    }
  }
  if !state.closed() {
    raise WrongPeriodLength(repetition.total, order.length())
  }
  state.plan(order)
}

///|
pub fn Graph::verify_runs(
  self : Graph,
  runs : ArrayView[Run],
  max_firings~ : Int32 = 100000,
) -> Plan raise {
  self.verify_runs_with(
    self.balance(max_firings~),
    runs,
    self.configured_caps(),
  )
}
