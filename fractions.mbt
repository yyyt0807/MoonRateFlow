///|
priv struct Fraction {
  numerator : @bigint.BigInt
  denominator : @bigint.BigInt
}

///|
fn big(n : Int32) -> @bigint.BigInt {
  @bigint.BigInt::from_int(n)
}

///|
fn gcd(a : @bigint.BigInt, b : @bigint.BigInt) -> @bigint.BigInt {
  let mut x = a
  let mut y = b
  while !y.is_zero() {
    let remainder = x % y
    x = y
    y = remainder
  }
  x
}

///|
fn Fraction::one() -> Fraction {
  { numerator: big(1), denominator: big(1), }
}

///|
fn Fraction::scale(self : Fraction, p : Int32, c : Int32) -> Fraction {
  // Cancellation here also prevents very long intermediate decimal strings.
  let n = self.numerator * big(p)
  let d = self.denominator * big(c)
  let f = gcd(n, d)
  { numerator: n / f, denominator: d / f, }
}

///|
fn Fraction::same(self : Fraction, other : Fraction) -> Bool {
  self.numerator == other.numerator && self.denominator == other.denominator
}

///|
fn cycle_total(rates : Array[Int32]) -> Int32 {
  let mut total = 0
  for n in rates {
    total += n
  }
  total
}
