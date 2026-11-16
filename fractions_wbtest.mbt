///|
test "balance fractions cancel cross factors before they grow" {
  let one = Fraction::one()
  let mut rate = one
  for _ in 0..<100 {
    rate = rate.scale(1000000, 3)
  }
  assert_true(rate.numerator.bit_length() > 1000)
  for _ in 0..<100 {
    rate = rate.scale(3, 1000000)
  }
  assert_true(rate.same(one))
}

///|
test "maximum phase totals fit the validated integer representation" {
  assert_eq(cycle_total(Array::make(1024, 1000000)), 1024000000)
}
