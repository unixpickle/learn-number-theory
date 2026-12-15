public struct Polynomial<F: FieldElement>: Equatable, Hashable, CustomStringConvertible {
  public static var zero: Self { Self(coeffs: []) }
  public var isZero: Bool { coeffs.isEmpty }
  public var isOne: Bool { coeffs.count == 1 && coeffs[0].isOne }

  public var description: String {
    var components = [String]()
    for (i, coeff) in coeffs.enumerated() {
      if coeff.isZero {
        continue
      }
      if i == 0 {
        components.append("\(coeff)")
      } else if i == 1 {
        components.append("\(coeff)*x")
      } else {
        components.append("\(coeff)*x^\(i)")
      }
    }
    if components.isEmpty {
      return "0"
    }
    return components.joined(separator: " + ")
  }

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

  public func factor(field: FiniteField<F>) -> [Self] {
    if self.coeffs.count < 2 {
      return [self]
    }
    // Depth first search over factors up to half our degree.
    var nodes: [[F]] = [[]]
    while let node = nodes.popLast() {
      if node.count * 2 >= coeffs.count {
        let polynomial = Self(coeffs: node)
        if polynomial.degree > 0 {
          let result = quotientAndRemainder(dividingBy: polynomial)
          if result.remainder.isZero {
            var terms = polynomial.factor(field: field)
            if !result.quotient.isOne {
              terms.append(contentsOf: result.quotient.factor(field: field))
            }
            return terms
          }
        }
      } else {
        for value in field.elements {
          nodes.append(node + [value])
        }
      }
    }
    return [self]
  }

  /// Find a*x + b*y = gcd
  public static func extendedEuclid(_ x: Self, _ y: Self) -> (gcd: Self, a: Self, b: Self) {
    var x = x
    var y = y
    let one = x.quotientAndRemainder(dividingBy: x).quotient
    let zero = Self.zero
    var xCoeffs = (one, zero)
    var yCoeffs = (zero, one)
    while !y.isZero {
      let (quotient, remainder) = x.quotientAndRemainder(dividingBy: y)
      (xCoeffs, yCoeffs) = (
        yCoeffs, (xCoeffs.0 - yCoeffs.0 * quotient, xCoeffs.1 - yCoeffs.1 * quotient)
      )
      (x, y) = (y, remainder)
    }
    return (gcd: x, a: xCoeffs.0, b: xCoeffs.1)
  }
}

public struct FieldExtension<F: FieldElement>: Equatable, FieldElement {
  public var isZero: Bool { value.isZero }
  public var isOne: Bool { value.isOne }

  public let value: Polynomial<F>
  public let modulus: Polynomial<F>

  public init(value: Polynomial<F>, modulus: Polynomial<F>) {
    (self.value, _) = value.quotientAndRemainder(dividingBy: modulus)
    self.modulus = modulus
  }

  public func inverse() -> Self {
    let result = Polynomial<F>.extendedEuclid(value, modulus)
    assert(result.gcd.isOne)
    return Self(value: result.a, modulus: modulus)
  }

  public static func + (lhs: FieldExtension<F>, rhs: FieldExtension<F>) -> FieldExtension<F> {
    assert(lhs.modulus == rhs.modulus)
    return Self(value: lhs.value + rhs.value, modulus: rhs.modulus)
  }

  public static func - (lhs: FieldExtension<F>, rhs: FieldExtension<F>) -> FieldExtension<F> {
    assert(lhs.modulus == rhs.modulus)
    return Self(value: lhs.value - rhs.value, modulus: rhs.modulus)
  }

  public static func * (lhs: FieldExtension<F>, rhs: FieldExtension<F>) -> FieldExtension<F> {
    assert(lhs.modulus == rhs.modulus)
    return Self(value: lhs.value * rhs.value, modulus: rhs.modulus)
  }

  public static func / (lhs: FieldExtension<F>, rhs: FieldExtension<F>) -> FieldExtension<F> {
    return lhs * rhs.inverse()
  }
}
