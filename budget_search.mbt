///|
/// Find the minimum sum of FIFO capacities within a requested budget.
/// An incomplete search makes no feasibility or optimality claim.
pub fn Graph::fit_budget(
  self : Graph,
  tokens : Int64,
  max_states~ : Int32 = 1024,
  max_firings~ : Int32 = 100000,
) -> BudgetSearch raise {
  if tokens < 0L {
    raise InvalidBudget(-1)
  }
  if max_states < 1 ||
    max_states > 100000 ||
    max_states.to_int64() * self.channel_count().to_int64() > 4194304L {
    raise InvalidBudget(max_states)
  }
  let q = self.balance(max_firings~)
  let low = self.capacity_lower_bounds()
  let minimum = FixedArray::makei(low.length(), i => low[i])
  let total = capacity_sum(minimum)
  if total > tokens {
    return BudgetImpossible(0)
  }
  let top = self.configured_caps()
  for i in 0..<low.length() {
    if low[i] > top[i] {
      return BudgetImpossible(0)
    }
  }
  let known = match self.schedule_with(q, top) {
    Blocked(_) => return BudgetImpossible(1)
    Scheduled(plan) =>
      if plan.total_buffer_tokens() <= tokens {
        Some(plan)
      } else {
        None
      }
  }
  let frontier : CapQueue = { heap: [], }
  let visited : Map[Bytes, Bool] = Map([])
  frontier.insert({ caps: minimum, total, serial: 0, })
  visited[capacity_key(minimum)] = true
  let mut tried = 0
  while frontier.remove() is Some(point) {
    tried += 1
    match self.schedule_with(q, point.caps) {
      Scheduled(p) => return Optimal(p, tried)
      Blocked(stalled) =>
        for (_, why) in stalled.reasons {
          guard why is NeedSpace(id, needed, available) else { continue }
          // Every feasible vector dominating this point must unblock at
          // least one of these first obstructions at the same occupancy.
          let raised = point.caps[id] + needed - available
          let cost = point.total + (raised - point.caps[id]).to_int64()
          if raised > top[id] || cost > tokens {
            continue
          }
          let next = copy_limits(point.caps)
          next[id] = raised
          let key = capacity_key(next)
          if visited.contains(key) {
            continue
          }
          let serial = visited.length()
          if serial >= max_states {
            return SearchLimited(tried, known)
          }
          visited[key] = true
          frontier.insert({ caps: next, total: cost, serial, })
        }
    }
  }
  BudgetImpossible(tried)
}
