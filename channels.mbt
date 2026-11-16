///|
fn check_rates(
  values : ArrayView[Int32],
  phases : Int32,
) -> Array[Int32] raise FlowError {
  if values.length() != phases {
    raise InvalidRateLength(phases, values.length())
  }
  let out = Array(capacity=phases)
  let mut nonzero = false
  for rate in values {
    if rate < 0 || rate > 1000000 {
      raise InvalidRate(rate)
    }
    if rate > 0 {
      nonzero = true
    }
    out.push(rate)
  }
  if !nonzero {
    raise ZeroTotalRate
  }
  out
}

///|
pub fn Draft::channel(
  self : Draft,
  from : Int32,
  to : Int32,
  produced : ArrayView[Int32],
  consumed : ArrayView[Int32],
  initial~ : Int32 = 0,
  capacity~ : Int32 = 1000000,
) -> Int32 raise FlowError {
  if self.channels.length() == 4096 {
    raise GraphSizeLimit
  }
  if from < 0 || from >= self.actors.length() {
    raise InvalidActor(from)
  }
  if to < 0 || to >= self.actors.length() {
    raise InvalidActor(to)
  }
  if capacity < 1 || capacity > 1000000 {
    raise InvalidCapacity(capacity)
  }
  if initial < 0 || initial > capacity {
    raise InitialOverCapacity(initial, capacity)
  }
  let p = check_rates(produced, self.actors[from].phases)
  let c = check_rates(consumed, self.actors[to].phases)
  let index = self.channels.length()
  self.channels.push({
    source: from,
    target: to,
    produced: p,
    consumed: c,
    initial,
    capacity,
  })
  index
}

///|
pub fn Draft::sdf(
  self : Draft,
  from : Int32,
  to : Int32,
  produce : Int32,
  consume : Int32,
  initial~ : Int32 = 0,
  capacity~ : Int32 = 1000000,
) -> Int32 raise FlowError {
  self.channel(from, to, [produce], [consume], initial~, capacity~)
}
