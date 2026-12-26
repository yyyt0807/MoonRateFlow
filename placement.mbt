///|
/// A packed host-side arena. Byte offsets assume an aligned base.
/// Strides include any padding inside a slot.
pub(all) struct BufferLayout {
  offsets : Array[Int64]
  bytes : Int64
  base_alignment : Int32
}

///|
#derive(Debug, Eq)
pub suberror LayoutError {
  WrongLayoutCount(Int32, Int32, Int32)
  InvalidSlot(Int32, Int32, Int32)
  ArenaTooSmall(Int64, Int64)
}

///|
pub extend LayoutError with Eq::{equal, not_equal}

///|
pub extend LayoutError with @debug.Debug::{to_repr}

///|
/// Lay out peak FIFO slots in channel order. Each stride must preserve
/// its channel alignment. This models fixed-size host storage, not GC cost.
pub fn Plan::buffer_layout(
  self : Plan,
  strides : ArrayView[Int32],
  alignments : ArrayView[Int32],
  max_bytes~ : Int64 = 9223372036854775807L,
) -> BufferLayout raise LayoutError {
  let n = self.peaks.length()
  if strides.length() != n || alignments.length() != n {
    raise WrongLayoutCount(n, strides.length(), alignments.length())
  }
  let offsets = []
  let mut bytes = 0L
  let mut base_alignment = 1
  for i in 0..<n {
    let stride = strides[i]
    let align = alignments[i]
    if stride <= 0 ||
      align <= 0 ||
      (align & (align - 1)) != 0 ||
      stride % align != 0 {
      raise InvalidSlot(i, stride, align)
    }
    base_alignment = base_alignment.max(align)
    let a = align.to_int64()
    bytes += (a - bytes % a) % a
    offsets.push(bytes)
    // <=4096 channels x (1,000,000 slots x Int32.MAX + alignment).
    bytes += self.peaks[i].to_int64() * stride.to_int64()
  }
  if bytes > max_bytes {
    raise ArenaTooSmall(bytes, max_bytes)
  }
  { offsets, bytes, base_alignment, }
}

///|
/// Move a snapshot onto another verified order even mid-period. Exactly
/// the same invocations per actor must already have committed. Queue counts
/// alone cannot detect duplicated work, e.g. isolated or zero-rate actors.
/// Tokens follow restore's shallow-copy contract. Host state stays external.
pub fn[T] Checkpoint::resume_on(
  self : Checkpoint[T],
  target : Plan,
  max_tokens~ : Int32 = 1000000,
) -> Machine[T] raise RuntimeError {
  ignore(self.find_handoff(target, max_tokens, false))
  target.restore_at(self.step, self.periods, self.tokens[:], max_tokens~)
}

///|
/// Number of additional source firings until resume_on can switch to target.
/// Does not execute handlers or copy payloads. Recheck the live checkpoint
/// after the source firings commit, especially if a callback failed.
pub fn[T] Checkpoint::steps_to_resume(
  self : Checkpoint[T],
  target : Plan,
  max_tokens~ : Int32 = 1000000,
) -> Int32 raise RuntimeError {
  self.find_handoff(target, max_tokens, true)
}

///|
fn[T] Checkpoint::find_handoff(
  self : Checkpoint[T],
  target : Plan,
  max_tokens : Int32,
  lookahead : Bool,
) -> Int32 raise RuntimeError {
  let src = self.plan.graph
  let dst = target.graph
  if src.actor_count() != dst.actor_count() ||
    src.channel_count() != dst.channel_count() ||
    self.plan.size() != target.size() {
    raise InvalidCheckpoint
  }
  target.make_rings(max_tokens)
  for i, actor in src.actors {
    let other = dst.actors[i]
    if actor.name != other.name || actor.phases != other.phases {
      raise InvalidCheckpoint
    }
  }
  for i, c in src.channels {
    let other = dst.channels[i]
    if c.source != other.source ||
      c.target != other.target ||
      c.initial != other.initial ||
      c.produced != other.produced ||
      c.consumed != other.consumed {
      raise InvalidCheckpoint
    }
  }
  let delta = FixedArray::make(src.actor_count(), 0)
  let mut different = 0
  // Track the number of nonzero actor deltas so a prefix costs O(1) to test.
  fn adjust(actor : Int32, by : Int32) -> Unit {
    if delta[actor] == 0 {
      different += 1
    }
    delta[actor] += by
    if delta[actor] == 0 {
      different -= 1
    }
  }
  if self.step == 0 {
    return 0
  }
  let stop = if lookahead { self.plan.size() } else { self.step }
  for i in 0..<stop {
    adjust(self.plan.order[i], 1)
    adjust(target.order[i], -1)
    if i + 1 >= self.step && different == 0 {
      if i + 1 == self.plan.size() && self.periods == 0xffff_ffff_ffff_ffffUL {
        raise PeriodCounterOverflow
      }
      return i + 1 - self.step
    }
  }
  raise InvalidCheckpoint
}
