# Use one primitive period and atomic firings

A plan always represents one primitive positive repetition per weak component. Disconnected components may have different cycle counts and a plan can interleave them arbitrarily. A firing must read all its input tokens before writing any output tokens, including self-loops; this makes its occupancy effect unambiguous and allows the runtime to commit queues after validating the callback.
