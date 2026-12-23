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
  for i in 0..<self.step {
    delta[self.plan.order[i]] += 1
    delta[target.order[i]] -= 1
  }
  for n in delta {
    if n != 0 {
      raise InvalidCheckpoint
    }
  }
  target.restore_at(self.step, self.periods, self.tokens[:], max_tokens~)
}
