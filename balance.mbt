///|
#derive(Debug, Eq)
pub suberror BalanceError {
  InconsistentRates(Int32)
  PeriodTooLarge(Int32)
}

///|
pub extend BalanceError with @debug.Debug::{to_repr}

///|
pub extend BalanceError with Eq::{equal, not_equal}

///|
pub struct Repetition {
  priv cycles : FixedArray[Int32]
  priv firings : FixedArray[Int32]
  priv total : Int32
}

///|
pub fn Repetition::cycles(self : Repetition) -> Array[Int32] {
  Array::makei(self.cycles.length(), i => self.cycles[i])
}

///|
pub fn Repetition::firings(self : Repetition) -> Array[Int32] {
  Array::makei(self.firings.length(), i => self.firings[i])
}

///|
pub fn Repetition::size(self : Repetition) -> Int32 {
  self.total
}

///|
fn Graph::ratios(
  self : Graph,
  component : Array[Int32],
  values : FixedArray[Fraction?],
  totals : FixedArray[(Int32, Int32)],
) -> Unit raise BalanceError {
  let start = component[0]
  values[start] = Some(Fraction::one())
  let queue = [start]
  let mut cursor = 0
  while cursor < queue.length() {
    let actor = queue[cursor]
    cursor += 1
    let value = values[actor].unwrap()
    for edges in [self.incoming[actor], self.outgoing[actor]] {
      for id in edges {
        let edge = self.channels[id]
        let (p, c) = totals[id]
        let forward = actor == edge.source
        let peer = if forward { edge.target } else { edge.source }
        let rate = if forward { value.scale(p, c) } else { value.scale(c, p) }
        match values[peer] {
          Some(previous) =>
            if !previous.same(rate) {
              raise InconsistentRates(id)
            }
          None => {
            values[peer] = Some(rate)
            queue.push(peer)
          }
        }
      }
    }
  }
}

///|
pub fn Graph::balance(
  self : Graph,
  max_firings~ : Int32 = 100000,
) -> Repetition raise {
  if max_firings < 1 || max_firings > 1000000 {
    raise InvalidBudget(max_firings)
  }
  let n = self.actor_count()
  let values : FixedArray[Fraction?] = FixedArray::make(n, None)
  let counts = FixedArray::make(n, 0)
  let firings = FixedArray::make(n, 0)
  let totals = FixedArray::makei(self.channel_count(), i => {
    let e = self.channels[i]
    (cycle_total(e.produced), cycle_total(e.consumed))
  })
  let mut total = 0
  for component in self.components() {
    self.ratios(component, values, totals)
    let mut multiple = big(1)
    for i in component {
      let d = values[i].unwrap().denominator
      multiple = multiple / gcd(multiple, d) * d
      if multiple.compare_int(max_firings) > 0 {
        raise PeriodTooLarge(max_firings)
      }
    }
    for i in component {
      let f = values[i].unwrap()
      let cycles = f.numerator * (multiple / f.denominator)
      let steps = cycles * big(self.actors[i].phases)
      if steps.compare_int(max_firings - total) > 0 {
        raise PeriodTooLarge(max_firings)
      }
      counts[i] = cycles.to_int()
      firings[i] = steps.to_int()
      total += firings[i]
    }
  }
  { cycles: counts, firings, total, }
}
