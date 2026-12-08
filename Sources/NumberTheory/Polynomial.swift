public struct Polynomial<F: FieldElement>: Equatable {
  public static var zero: Self { Self(coeffs: []) }
  public var isZero: Bool { coeffs.isEmpty }

  /// The polynomial is defined as coeffs[0] + x*coeffs[1] + x^2*coeffs[2] ...
  /// The final element must be non-zero.
  public let coeffs: [F]

  public var degree: Int { max(0, coeffs.count - 1) }

  public init(coeffs: [F]) {
    var coeffs = coeffs
    while coeffs.last?.isZero ?? false {
      coeffs.removeLast()
    }
    self.coeffs = coeffs
  }

  public init(power: Int, coeff: F) {
    var c = Array(repeating: coeff - coeff, count: power + 1)
    c[power] = coeff
    self.coeffs = c
  }

  public static func * (lhs: Self, rhs: Self) -> Self {
    guard let someValue = lhs.coeffs.first ?? rhs.coeffs.first else {
      return Self.zero
    }
    let zero = someValue - someValue
    assert(zero.isZero)

    var result = [F](repeating: zero, count: lhs.coeffs.count + rhs.coeffs.count)
    for (i, x) in rhs.coeffs.enumerated() {
      for (j, y) in lhs.coeffs.enumerated() {
        result[i + j] = result[i + j] + x * y
      }
    }
    return Polynomial(coeffs: result)
  }

  public static func + (lhs: Self, rhs: Self) -> Self {
    binary(lhs: lhs, rhs: rhs, op: +)
  }

  public static func - (lhs: Self, rhs: Self) -> Self {
    binary(lhs: lhs, rhs: rhs, op: -)
  }

  private static func binary(lhs: Self, rhs: Self, op: (F, F) -> F) -> Self {
    guard let someValue = lhs.coeffs.first ?? rhs.coeffs.first else {
      return Self(coeffs: [])
    }
    let zero = someValue - someValue
    var result = [F](repeating: zero, count: max(lhs.coeffs.count, rhs.coeffs.count))
    for (i, x) in lhs.coeffs.enumerated() {
      result[i] = x
    }
    for (i, x) in rhs.coeffs.enumerated() {
      result[i] = op(result[i], x)
    }
    return Self(coeffs: result)
  }

  public func quotientAndRemainder(dividingBy divisor: Self) -> (
    quotient: Self, remainder: Self
  ) {
    precondition(!divisor.isZero, "cannot divide by zero")

    var quotient = Self.zero
    var remainder = self
    while remainder.coeffs.count >= divisor.coeffs.count {
      let ratio = remainder.coeffs.last! / divisor.coeffs.last!
      let factor = Self(power: remainder.degree - divisor.degree, coeff: ratio)
      quotient = quotient + factor
      remainder = remainder - factor * divisor
    }
    return (quotient, remainder)
  }
}
