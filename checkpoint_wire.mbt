///|
#derive(Eq, Debug)
pub suberror CheckpointError {
  CheckpointSize(Int32, Int32)
  TokenCodecError(Int32, Int32, String)
}

///|
pub extend CheckpointError with Eq::{equal, not_equal}

///|
pub extend CheckpointError with @debug.Debug::{to_repr}

///|
fn Reader::read64(self : Reader) -> UInt64 raise WireError {
  let mut n = 0UL
  for _ in 0..<8 {
    n = (n << 8) | self.byte().to_uint64()
  }
  n
}

///|
fn write64(out : Array[Byte], n : UInt64) -> Unit {
  for i in 0..<8 {
    out.push((n >> ((7 - i) * 8)).to_byte())
  }
}

///|
fn check_checkpoint_limit(max_bytes : Int32) -> Unit raise CheckpointError {
  if max_bytes < 16 || max_bytes > 67108864 {
    raise CheckpointSize(16, max_bytes)
  }
}

///|
fn put_packet(
  out : Array[Byte],
  data : Bytes,
  max_bytes : Int32,
) -> Unit raise CheckpointError {
  if data.length() > max_bytes - out.length() - 4 {
    raise CheckpointSize(data.length(), max_bytes)
  }
  write32(out, data.length())
  for byte in data {
    out.push(byte)
  }
}

///|
fn Reader::packet(self : Reader) -> BytesView raise WireError {
  let length = self.read32()
  if length > (self.bytes.length() - self.at).to_int64() {
    raise InvalidWire
  }
  let end = self.at + length.to_int()
  let view = self.bytes[self.at:end]
  self.at = end
  view
}

///|
/// A self-contained checkpoint encodes the checked plan and FIFO tokens.
/// It never guesses how an application's generic token should be encoded.
pub fn[T] Checkpoint::encode(
  self : Checkpoint[T],
  encode_token : (T) -> Result[Bytes, String],
  max_bytes~ : Int32 = 16777216,
) -> Bytes raise {
  check_checkpoint_limit(max_bytes)
  let out : Array[Byte] = [0x4d, 0x52, 0x43, 1]
  var_write(out, self.step)
  write64(out, self.periods)
  put_packet(out, self.plan.encode_bundle(), max_bytes)
  for ch in 0..<self.tokens.length() {
    for i in 0..<self.tokens[ch].length() {
      match encode_token(self.tokens[ch][i]) {
        Ok(bytes) => put_packet(out, bytes, max_bytes)
        Err(why) => raise TokenCodecError(ch, i, why)
      }
    }
  }
  Bytes::from_array(out[:])
}

///|
pub fn[T] decode_checkpoint(
  data : BytesView,
  decode_token : (BytesView) -> Result[T, String],
  max_bytes~ : Int32 = 16777216,
  max_tokens~ : Int32 = 1000000,
  max_firings~ : Int32 = 100000,
) -> Machine[T] raise {
  check_checkpoint_limit(max_bytes)
  if data.length() > max_bytes {
    raise CheckpointSize(data.length(), max_bytes)
  }
  let r = { bytes: data, at: 0, }
  if r.byte() != 0x4d || r.byte() != 0x52 || r.byte() != 0x43 || r.byte() != 1 {
    raise InvalidWire
  }
  let at = r.read_var()
  let periods = r.read64()
  let plan = decode_bundle(r.packet(), max_firings~).plan()
  if plan.size() == 0 {
    if at != 0 || periods != 0 {
      raise InvalidCheckpoint
    }
  } else if at >= plan.size() {
    raise InvalidCheckpoint
  }
  plan.make_rings(max_tokens)
  let state = plan.execution_at(at)
  let mut occupied = 0L
  for n in state.used {
    occupied += n.to_int64()
  }
  if occupied * 4L > (data.length() - r.at).to_int64() {
    raise InvalidWire
  }
  // Validate the complete packet framing before invoking application code.
  // Rewind and decode straight into the final rings, without retaining rows
  // or repeating the schedule prefix replay.
  let payload_start = r.at
  for _ in 0..<occupied.to_int() {
    ignore(r.packet())
  }
  if r.at != data.length() {
    raise InvalidWire
  }
  r.at = payload_start
  let queues = FixedArray::makei(plan.graph.channel_count(), ch => {
    let ring = Ring::new(plan.peaks[ch])
    for i in 0..<state.used[ch] {
      match decode_token(r.packet()) {
        Ok(token) => ring.push(token)
        Err(why) => raise TokenCodecError(ch, i, why)
      }
    }
    ring
  })
  let phases = FixedArray::makei(plan.graph.actor_count(), i => state.phase(i))
  { plan, queues, phases, busy: false, cursor: at, periods, }
}
