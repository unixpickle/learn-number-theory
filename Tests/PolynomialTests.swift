import NumberTheory
import Testing

@Test func testPolynomialMult() {
  for modulus in [2, 3, 5, 7] {
    // 1 + 3x + 2x^2
    let p1 = Polynomial<ModPrime<Int>>(coeffs: [
      .init(value: 1, modulus: modulus),
      .init(value: 3, modulus: modulus),
      .init(value: 2, modulus: modulus),
    ])

    // 2 + 4x
    let p2 = Polynomial<ModPrime<Int>>(coeffs: [
      .init(value: 2, modulus: modulus),
      .init(value: 4, modulus: modulus),
    ])

    // The product should be 2 + (2*3 + 4)x + (12 + 4)x^2 + 8x^3
    let expected = Polynomial<ModPrime<Int>>(coeffs: [
      .init(value: 2, modulus: modulus),
      .init(value: 2 * 3 + 4, modulus: modulus),
      .init(value: 12 + 4, modulus: modulus),
      .init(value: 8, modulus: modulus),
    ])

    let product = p1 * p2
    #expect(product == expected)
  }
}

@Test func testPolynomialDivision() {
  for modulus in [2, 3, 5, 7] {
    for _ in 0...100 {
      let p1 = Polynomial<ModPrime<Int>>(
        coeffs: (0..<5).map { _ in
          .init(value: (0..<modulus).randomElement()!, modulus: modulus)
        })
      let p2 = Polynomial<ModPrime<Int>>(
        coeffs: (0..<5).map { _ in
          .init(value: (0..<modulus).randomElement()!, modulus: modulus)
        })
      if p2.isZero {
        continue
      }
      let (quotient, remainder) = p1.quotientAndRemainder(dividingBy: p2)
      #expect(remainder.coeffs.count < p2.coeffs.count)
      #expect(quotient * p2 + remainder == p1)
    }
  }
}

@Test func testPolynomialEuclid() {
  for modulus in [2, 3, 5, 7] {
    for _ in 0...20 {
      let p1 = Polynomial<ModPrime<Int>>(
        coeffs: (0..<5).map { _ in
          .init(value: (0..<modulus).randomElement()!, modulus: modulus)
        })
      let p2 = Polynomial<ModPrime<Int>>(
        coeffs: (0..<5).map { _ in
          .init(value: (0..<modulus).randomElement()!, modulus: modulus)
        })
      let p3 = Polynomial<ModPrime<Int>>(
        coeffs: (0..<5).map { _ in
          .init(value: (0..<modulus).randomElement()!, modulus: modulus)
        })

      if p1.isZero || p2.isZero || p3.isZero {
        continue
      }

      // Test known factor
      let atLeastP1 = Polynomial.extendedEuclid(p1 * p2, p1 * p3).gcd
      #expect(atLeastP1.degree >= p1.degree)
      #expect(atLeastP1.quotientAndRemainder(dividingBy: p1).remainder.isZero)

      let (gcd, a, b) = Polynomial.extendedEuclid(p1, p2)
      #expect(a * p1 + b * p2 == gcd)
      #expect(p1.quotientAndRemainder(dividingBy: gcd).remainder.isZero)
      #expect(p2.quotientAndRemainder(dividingBy: gcd).remainder.isZero)
    }
  }
}

@Test func testPolynomialFactor() {
  for modulus in [2, 3, 5, 7] {
    // x^2 + 1
    let p1 = Polynomial<ModPrime<Int>>(coeffs: [
      .init(value: 1, modulus: modulus),
      .init(value: 0, modulus: modulus),
      .init(value: 1, modulus: modulus),
    ])

    // x^3 + 1 = (x+1)*(x^2-x+1)
    let p2 = Polynomial<ModPrime<Int>>(coeffs: [
      .init(value: 1, modulus: modulus),
      .init(value: 0, modulus: modulus),
      .init(value: 0, modulus: modulus),
      .init(value: 1, modulus: modulus),
    ])

    let field = FiniteField(
      elements: (0..<modulus).map({ ModPrime(value: $0, modulus: modulus) }),
      zero: ModPrime(value: 0, modulus: modulus),
      one: ModPrime(value: 1, modulus: modulus)
    )
    let factors = (p1 * p2).factor(field: field)
    #expect(
      factors.reduce(Polynomial<ModPrime<Int>>(coeffs: [.init(value: 1, modulus: modulus)]), *)
        == (p1 * p2))
  }
}
