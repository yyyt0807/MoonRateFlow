///|
/// Clone queue payloads explicitly. The copier must not mutate the source.
/// Caller-owned callback state and external I/O are outside this snapshot.
pub fn[T] Machine::fork(
  self : Machine[T],
  copy_token~ : (T) -> T,
  max_tokens~ : Int32 = 1000000,
) -> Machine[T] raise RuntimeError {
  if self.busy {
    raise ReentrantStep
  }
  // Check the Int64 storage count before invoking any application copier.
  self.plan.make_rings(max_tokens)
  self.busy = true
  defer {
    self.busy = false
  }
  // This machine already has a verified marking and phase vector. Clone them
  // directly rather than replaying every firing before the current cursor.
  let queues = FixedArray::makei(self.queues.length(), channel => {
    let source = self.queues[channel]
    let ring = Ring::new(self.plan.peaks[channel])
    for token in source.read(source.used) {
      ring.push(copy_token(token))
    }
    ring
  })
  {
    plan: self.plan,
    queues,
    phases: FixedArray::makei(self.phases.length(), i => self.phases[i]),
    busy: false,
    cursor: self.cursor,
    periods: self.periods,
  }
}

///|
/// Commit all requested firings or leave the machine queues/cursor unchanged.
/// Payload isolation requires a suitable copier and side-effect-free handlers.
/// Temporary storage includes a second machine, outside the plan's FIFO count.
pub fn[T] Machine::run_atomic(
  self : Machine[T],
  handlers : ArrayView[Handler[T]],
  budget : Int32,
  copy_token~ : (T) -> T,
  max_tokens~ : Int32 = 1000000,
) -> Int32 raise {
  if budget < 0 || budget > 1000000 {
    raise InvalidBudget(budget)
  }
  let expected = self.plan.graph.actor_count()
  if handlers.length() != expected {
    raise WrongHandlerCount(expected, handlers.length())
  }
  if self.busy {
    raise ReentrantStep
  }
  if budget == 0 || self.plan.size() == 0 {
    return 0
  }
  // Capture the original before guarding it against callback reentry.
  let trial = self.fork(copy_token~, max_tokens~)
  self.busy = true
  defer {
    self.busy = false
  }
  let ran = trial.run(handlers, budget)
  for i in 0..<self.queues.length() {
    self.queues[i] = trial.queues[i]
  }
  for i in 0..<self.phases.length() {
    self.phases[i] = trial.phases[i]
  }
  self.cursor = trial.cursor
  self.periods = trial.periods
  ran
}
