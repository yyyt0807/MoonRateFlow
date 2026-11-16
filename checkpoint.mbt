///|
pub struct Checkpoint[T] {
  priv plan : Plan
  priv step : Int32
  priv periods : UInt64
  priv tokens : Array[Array[T]]
}

///|
pub fn[T] Checkpoint::position(self : Checkpoint[T]) -> Int32 {
  self.step
}

///|
pub fn[T] Checkpoint::periods(self : Checkpoint[T]) -> UInt64 {
  self.periods
}

///|
pub fn[T] Checkpoint::tokens(self : Checkpoint[T]) -> Array[Array[T]] {
  self.tokens.map(xs => xs.copy())
}

///|
pub fn[T] Machine::checkpoint(self : Machine[T]) -> Checkpoint[T] {
  let tokens = Array::makei(self.queues.length(), i => {
    let q = self.queues[i]
    q.read(q.used)
  })
  { plan: self.plan, step: self.cursor, periods: self.periods, tokens, }
}

///|
fn Plan::execution_at(self : Plan, position : Int32) -> Execution {
  let replay = Execution::new(self.graph, self.repetition, self.caps)
  for i in 0..<position {
    replay.fire(self.order[i])
  }
  replay
}

///|
/// Restore queue state for this plan. The caller must associate it with
/// the same graph and restore external actor state independently.
pub fn[T] Plan::restore_at(
  self : Plan,
  position : Int32,
  periods : UInt64,
  tokens : ArrayView[Array[T]],
  max_tokens~ : Int32 = 1000000,
) -> Machine[T] raise RuntimeError {
  if self.size() == 0 {
    if position != 0 || periods != 0 {
      raise InvalidCheckpoint
    }
  } else if position < 0 || position >= self.size() {
    raise InvalidCheckpoint
  }
  let n = self.graph.channel_count()
  if tokens.length() != n {
    raise InvalidCheckpoint
  }
  self.make_rings(max_tokens)
  let replay = self.execution_at(position)
  for i in 0..<n {
    if tokens[i].length() != replay.used[i] {
      raise InvalidCheckpoint
    }
  }
  let queues = FixedArray::makei(n, i => {
    let q = Ring::new(self.peaks[i])
    for x in tokens[i] {
      q.push(x)
    }
    q
  })
  let phases = FixedArray::makei(self.graph.actor_count(), i => replay.phase(i))
  { plan: self, queues, phases, busy: false, cursor: position, periods, }
}

///|
pub fn[T] Checkpoint::restore(
  self : Checkpoint[T],
  max_tokens~ : Int32 = 1000000,
) -> Machine[T] raise RuntimeError {
  self.plan.restore_at(self.step, self.periods, self.tokens[:], max_tokens~)
}
