///|
#derive(Debug, Eq)
pub suberror RuntimeError {
  WrongInitialChannels(Int32, Int32)
  WrongInitialTokens(Int32, Int32, Int32)
  BufferBudgetExceeded(Int64, Int32)
  WrongHandlerCount(Int32, Int32)
  ActorRejected(Int32, String)
  WrongOutputPorts(Int32, Int32, Int32)
  WrongOutputTokens(Int32, Int32, Int32)
  ReentrantStep
  PeriodCounterOverflow
  InvalidCheckpoint
}

///|
pub extend RuntimeError with @debug.Debug::{to_repr}

///|
pub extend RuntimeError with Eq::{equal, not_equal}

///|
pub struct Machine[T] {
  priv plan : Plan
  priv queues : FixedArray[Ring[T]]
  priv phases : FixedArray[Int32]
  priv mut busy : Bool
  priv mut cursor : Int32
  priv mut periods : UInt64
}

///|
pub fn Plan::total_buffer_tokens(self : Plan) -> Int64 {
  let mut total = 0L
  for peak in self.peaks {
    total += peak.to_int64()
  }
  total
}

///|
fn Plan::make_rings(self : Plan, max_tokens : Int32) -> Unit raise RuntimeError {
  if max_tokens < 0 || self.total_buffer_tokens() > max_tokens.to_int64() {
    raise BufferBudgetExceeded(self.total_buffer_tokens(), max_tokens)
  }
}

///|
pub fn[T] Machine::new(
  plan : Plan,
  initial : ArrayView[Array[T]],
  max_tokens~ : Int32 = 1000000,
) -> Machine[T] raise RuntimeError {
  let count = plan.graph.channel_count()
  if initial.length() != count {
    raise WrongInitialChannels(count, initial.length())
  }
  for i in 0..<count {
    let n = plan.graph.channels[i].initial
    if initial[i].length() != n {
      raise WrongInitialTokens(i, n, initial[i].length())
    }
  }
  plan.make_rings(max_tokens)
  let queues = FixedArray::makei(count, i => {
    let ring = Ring::new(plan.peaks[i])
    for token in initial[i] {
      ring.push(token)
    }
    ring
  })
  {
    plan,
    queues,
    phases: FixedArray::make(plan.graph.actor_count(), 0),
    busy: false,
    cursor: 0,
    periods: 0,
  }
}

///|
pub fn[T] Machine::position(self : Machine[T]) -> Int32 {
  self.cursor
}

///|
pub fn[T] Machine::periods(self : Machine[T]) -> UInt64 {
  self.periods
}

///|
pub fn[T] Machine::contents(
  self : Machine[T],
  channel : Int32,
) -> Array[T] raise FlowError {
  if channel < 0 || channel >= self.queues.length() {
    raise InvalidChannel(channel)
  }
  let ring = self.queues[channel]
  ring.read(ring.used)
}

///|
pub fn[T] Machine::next(self : Machine[T]) -> Firing? {
  if self.plan.size() == 0 {
    return None
  }
  let actor = self.plan.order[self.cursor]
  Some(self.plan.graph.describe(actor, self.phases[actor], self.cursor))
}
