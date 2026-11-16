///|
pub type Handler[T] = (Firing, Array[Array[T]]) -> Result[
  Array[Array[T]],
  String,
]

///|
fn[T] Machine::validate_outputs(
  self : Machine[T],
  fire : Firing,
  rows : Array[Array[T]],
) -> Unit raise RuntimeError {
  let ports = fire.output
  if rows.length() != ports.length() {
    raise WrongOutputPorts(fire.actor, ports.length(), rows.length())
  }
  for i in 0..<ports.length() {
    let port = ports[i]
    if rows[i].length() != port.count {
      raise WrongOutputTokens(port.channel, port.count, rows[i].length())
    }
  }
}

///|
fn[T] Machine::commit_firing(
  self : Machine[T],
  fire : Firing,
  rows : Array[Array[T]],
) -> Unit {
  for port in fire.input {
    self.queues[port.channel].drop(port.count)
  }
  for i in 0..<fire.output.length() {
    let queue = self.queues[fire.output[i].channel]
    for token in rows[i] {
      queue.push(token)
    }
  }
  self.phases[fire.actor] = (fire.phase + 1) %
    self.plan.graph.actors[fire.actor].phases
  self.cursor += 1
  if self.cursor == self.plan.size() {
    self.cursor = 0
    self.periods += 1
  }
}

///|
/// Advance one firing only after all outputs match their declared counts.
/// The runtime cannot roll back external or mutable payload side effects.
pub fn[T] Machine::step(
  self : Machine[T],
  handler : Handler[T],
) -> Bool raise RuntimeError {
  if self.busy {
    raise ReentrantStep
  }
  guard self.next() is Some(fire) else { return false }
  if self.cursor + 1 == self.plan.size() &&
    self.periods == 0xffff_ffff_ffff_ffffUL {
    raise PeriodCounterOverflow
  }
  let input = fire.input.map(port => self.queues[port.channel].read(port.count))
  self.busy = true
  let response = handler(fire, input)
  self.busy = false
  let output = match response {
    Ok(value) => value
    Err(message) => raise ActorRejected(fire.actor, message)
  }
  self.validate_outputs(fire, output)
  self.commit_firing(fire, output)
  true
}
