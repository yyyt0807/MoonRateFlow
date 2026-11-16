///|
#derive(Debug, Eq)
pub(all) struct Port {
  channel : Int32
  count : Int32
}

///|
pub extend Port with @debug.Debug::{to_repr}

///|
pub extend Port with Eq::{equal, not_equal}

///|
pub struct Firing {
  priv actor : Int32
  priv phase : Int32
  priv step : Int32
  priv input : Array[Port]
  priv output : Array[Port]
}

///|
pub fn Firing::actor(self : Firing) -> Int32 {
  self.actor
}

///|
pub fn Firing::phase(self : Firing) -> Int32 {
  self.phase
}

///|
pub fn Firing::step(self : Firing) -> Int32 {
  self.step
}

///|
pub fn Firing::inputs(self : Firing) -> Array[Port] {
  self.input.copy()
}

///|
pub fn Firing::outputs(self : Firing) -> Array[Port] {
  self.output.copy()
}

///|
fn Graph::describe(
  self : Graph,
  actor : Int32,
  phase : Int32,
  step : Int32,
) -> Firing {
  let incoming = self.incoming[actor]
  let outgoing = self.outgoing[actor]
  {
    actor,
    phase,
    step,
    input: Array::makei(incoming.length(), i => {
      let channel = incoming[i]
      { channel, count: self.channels[channel].consumed[phase], }
    }),
    output: Array::makei(outgoing.length(), i => {
      let channel = outgoing[i]
      { channel, count: self.channels[channel].produced[phase], }
    }),
  }
}

///|
pub fn Graph::ports(
  self : Graph,
  actor : Int32,
  phase : Int32,
) -> (Array[Port], Array[Port])? {
  match self.actors.get(actor) {
    Some(a) =>
      if phase < 0 || phase >= a.phases {
        None
      } else {
        let f = self.describe(actor, phase, 0)
        Some((f.input, f.output))
      }
    None => None
  }
}
