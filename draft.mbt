///|
/// Typed failures from construction, optimization, verification and execution.
#derive(Debug, Eq)
pub suberror FlowError {
  InvalidPhaseCount(Int32)
  InvalidActor(Int32)
  InvalidChannel(Int32)
  InvalidRateLength(Int32, Int32)
  InvalidRate(Int32)
  InvalidCapacity(Int32)
  InitialOverCapacity(Int32, Int32)
  ZeroTotalRate
  GraphSizeLimit
  InvalidBudget(Int32)
}

///|
pub extend FlowError with @debug.Debug::{to_repr}

///|
pub extend FlowError with Eq::{equal, not_equal}

///|
priv struct ActorDef {
  name : String
  phases : Int32
}

///|
priv struct ChannelDef {
  source : Int32
  target : Int32
  produced : Array[Int32]
  consumed : Array[Int32]
  initial : Int32
  capacity : Int32
}

///|
/// Append-only model builder. Actor and channel IDs follow insertion order.
pub struct Draft {
  priv actors : Array[ActorDef]
  priv channels : Array[ChannelDef]
}

///|
pub fn Draft::new() -> Draft {
  { actors: [], channels: [], }
}

///|
pub fn Draft::actor(
  self : Draft,
  name : String,
  phases~ : Int32 = 1,
) -> Int32 raise FlowError {
  if phases < 1 || phases > 1024 {
    raise InvalidPhaseCount(phases)
  }
  if self.actors.length() == 1024 {
    raise GraphSizeLimit
  }
  let id = self.actors.length()
  self.actors.push({ name, phases, })
  id
}

///|
pub fn Draft::actor_count(self : Draft) -> Int32 {
  self.actors.length()
}

///|
pub fn Draft::channel_count(self : Draft) -> Int32 {
  self.channels.length()
}
