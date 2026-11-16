///|
/// Run at most budget firings, returning how many committed. The first
/// failed firing raises; previously committed firings remain visible.
pub fn[T] Machine::run(
  self : Machine[T],
  handlers : ArrayView[Handler[T]],
  budget : Int32,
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
  let mut ran = 0
  while ran < budget && self.plan.size() > 0 {
    let actor = self.plan.order[self.cursor]
    ignore(self.step(handlers[actor]))
    ran += 1
  }
  ran
}

///|
/// Finish the current period (one whole period if already at its boundary).
pub fn[T] Machine::run_period(
  self : Machine[T],
  handlers : ArrayView[Handler[T]],
) -> Int32 raise {
  self.run(handlers, self.plan.size() - self.cursor)
}
