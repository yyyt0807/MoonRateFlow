# Portable artifacts v1

All three-byte-or-shorter integer fields use unsigned base-128 little-endian varints, with the shortest representation required. u32 and u64 fields use big-endian bytes. Each magic prefix is three ASCII bytes followed by version byte 01.

- MRG (graph): actor count and edge count; one record per actor with varint UTF-8 byte length, bytes, phase count; one record per channel with source actor, target actor, initial count, capacity, production list and consumption list. The phase counts determine list lengths. The codec admits up to 1,024 actors, 4,096 channels, one million rate cells and 4,096 UTF-8 bytes per name. IDs are position-based.
- MRF (plan witness): actor count, channel count, expanded period length; one capacity per channel; pairs of actor ID and a nonzero consecutive run length until the period length is reached. Adjacent runs for the same actor are not permitted. A supplied graph is required; the decoder checks caps, rates, order and final occupancy. Two different graphs can accept the same witness.
- MRB (bundle): u32 graph byte length, complete MRG graph, and complete MRF witness. There is no separate plan length because the witness occupies the remaining bytes.
- MRC (runtime checkpoint): varint position inside the period, u64 completed period count, u32-length-prefixed MRB bundle, then u32-length-prefixed tokens in channel order and FIFO order. Expected token counts are derived from the verified period prefix. A user-provided codec defines each token payload. Outer bytes, position and all packet boundaries are checked before calling the token decoder.

Malformed framing, versions, noncanonical integers, and trailing bytes are rejected. These artifacts do not authenticate their origin or incorporate handler state. Supply limits appropriate to the deployment and use a separate application-level authenticity check where needed.
