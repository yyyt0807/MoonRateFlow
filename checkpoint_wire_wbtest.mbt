///|
fn encode_int_token(x : Int32) -> Result[Bytes, String] {
  if x >= 0 && x <= 255 {
    Ok(Bytes::make(1, x.to_byte()))
  } else {
    Err("range")
  }
}

///|
fn decode_int_token(bytes : BytesView) -> Result[Int32, String] {
  if bytes.length() == 1 {
    Ok(bytes[0].to_int())
  } else {
    Err("shape")
  }
}

///|
test "portable checkpoint reconstructs plan, phase and queued payloads" {
  let d = Draft::new()
  ignore(d.actor("split", phases=2))
  ignore(d.actor("join"))
  ignore(d.channel(0, 1, [1, 2], [3], capacity=3))
  let p = d.freeze().verify([0, 0, 1])
  let m : Machine[Int32] = Machine::new(p, [[]])
  ignore(m.step((_, _) => Ok([[17]])))
  let raw = m.checkpoint().encode(encode_int_token)
  let remote = decode_checkpoint(raw[:], decode_int_token)
  assert_eq(remote.position(), 1)
  assert_eq(remote.contents(0), [17])
  let h : Array[Handler[Int32]] = [
    (_, _) => Ok([[21, 22]]),
    (_, xs) => if xs == [[17, 21, 22]] { Ok([]) } else { Err("payload") },
  ]
  assert_eq(remote.run_period(h[:]), 2)
  assert_eq(remote.periods(), 1UL)
  assert_true(
    try {
      ignore(decode_checkpoint(raw[:], decode_int_token, max_tokens=2))
      false
    } catch {
      BufferBudgetExceeded(3L, 2) => true
      _ => false
    },
  )
}

///|
test "checkpoint token decoding fails deterministically at first bad token" {
  let d = Draft::new()
  ignore(d.actor("identity"))
  ignore(d.sdf(0, 0, 1, 1, initial=1, capacity=1))
  let m = Machine::new(d.freeze().verify([0]), [[255]])
  let raw = m.checkpoint().encode(encode_int_token)
  assert_true(
    try {
      ignore(
        decode_checkpoint(raw[:], _ => (Err("reject") : Result[Int32, String])),
      )
      false
    } catch {
      TokenCodecError(0, 0, "reject") => true
      _ => false
    },
  )
  assert_true(
    try {
      ignore(decode_checkpoint(raw[:raw.length() - 1], decode_int_token))
      false
    } catch {
      InvalidWire => true
      _ => false
    },
  )
}

///|
test "checkpoint framing errors cannot run a partial token decoder" {
  let d = Draft::new()
  ignore(d.actor("copy"))
  ignore(d.sdf(0, 0, 2, 2, initial=2, capacity=2))
  let m = Machine::new(d.freeze().verify([0]), [[24, 25]])
  let raw = m.checkpoint().encode(encode_int_token)
  let mut calls = 0
  let decode = bytes => {
    calls += 1
    decode_int_token(bytes)
  }
  assert_true(
    try {
      ignore(decode_checkpoint(raw[:raw.length() - 1], decode))
      false
    } catch {
      InvalidWire => true
      _ => false
    },
  )
  assert_eq(calls, 0)
  let restored = decode_checkpoint(raw[:], decode)
  assert_eq(restored.contents(0), [24, 25])
  assert_eq(calls, 2)
}
