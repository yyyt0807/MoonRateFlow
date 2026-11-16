///|
#derive(Debug, Eq)
pub suberror CapacityError {
  WrongCapacityCount(Int32, Int32)
  InvalidChannelLimit(Int32, Int32, Int32, Int32)
}

///|
pub extend CapacityError with @debug.Debug::{to_repr}

///|
pub extend CapacityError with Eq::{equal, not_equal}

///|
fn Graph::read_caps(
  self : Graph,
  caps : ArrayView[Int32],
) -> FixedArray[Int32] raise CapacityError {
  if caps.length() != self.channel_count() {
    raise WrongCapacityCount(self.channel_count(), caps.length())
  }
  for i in 0..<caps.length() {
    let e = self.channels[i]
    if caps[i] < e.initial || caps[i] < 1 || caps[i] > e.capacity {
      raise InvalidChannelLimit(i, caps[i], e.initial, e.capacity)
    }
  }
  FixedArray::makei(caps.length(), i => caps[i])
}

///|
pub fn Graph::compile_with_limits(
  self : Graph,
  caps : ArrayView[Int32],
  max_firings~ : Int32 = 100000,
) -> Schedule raise {
  self.schedule_with(self.balance(max_firings~), self.read_caps(caps))
}

///|
pub fn Graph::verify_with_limits(
  self : Graph,
  order : ArrayView[Int32],
  caps : ArrayView[Int32],
  max_firings~ : Int32 = 100000,
) -> Plan raise {
  self.replay(self.balance(max_firings~), order, self.read_caps(caps))
}

///|
fn ChannelDef::lower_bound(self : ChannelDef) -> Int32 {
  let mut lower = self.initial
  for x in self.produced {
    if x > lower {
      lower = x
    }
  }
  for x in self.consumed {
    if x > lower {
      lower = x
    }
  }
  lower
}

///|
pub fn Graph::capacity_lower_bounds(self : Graph) -> Array[Int32] {
  Array::makei(self.channel_count(), i => self.channels[i].lower_bound())
}
