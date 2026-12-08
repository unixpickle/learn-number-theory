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
    for _ in 0...20 {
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
      #expect(remainder.degree < p2.degree)
      #expect(quotient * p2 + remainder == p1)
    }
  }
}
