///|
#derive(Debug, Eq)
pub(all) struct ChannelChange {
  channel : Int32
  before : Int32
  consumed : Int32
  produced : Int32
  after : Int32
}

///|
pub extend ChannelChange with @debug.Debug::{to_repr}

///|
pub extend ChannelChange with Eq::{equal, not_equal}

///|
fn Execution::changes(self : Execution, actor : Int32) -> Array[ChannelChange] {
  let phase = self.phase(actor)
  let graph = self.graph
  let input = graph.incoming[actor]
  let output = graph.outgoing[actor]
  let mut i = 0
  let mut j = 0
  let result = Array(capacity=input.length() + output.length())
  while i < input.length() || j < output.length() {
    let a = input.get(i).unwrap_or(4096)
    let b = output.get(j).unwrap_or(4096)
    let id = if a < b { a } else { b }
    let e = graph.channels[id]
    let c = if a == id {
      i += 1
      e.consumed[phase]
    } else {
      0
    }
    let p = if b == id {
      j += 1
      e.produced[phase]
    } else {
      0
    }
    let before = self.used[id]
    result.push({
      channel: id,
      before,
      consumed: c,
      produced: p,
      after: before - c + p,
    })
  }
  result
}

///|
/// Visit a prefix without allocating a whole trace. A self-loop appears
/// once in the delta list, with both the read and write counts.
pub fn Plan::walk(
  self : Plan,
  count : Int32,
  visit : (Firing, Array[ChannelChange]) -> Bool,
) -> Int32 raise FlowError {
  if count < 0 || count > self.size() {
    raise InvalidBudget(count)
  }
  let replay = self.execution_at(0)
  let mut visited = 0
  while visited < count {
    let actor = self.order[visited]
    let fire = self.graph.describe(actor, replay.phase(actor), visited)
    let changes = replay.changes(actor)
    visited += 1
    if !visit(fire, changes) {
      break
    }
    replay.fire(actor)
  }
  visited
}
