import NumberTheory
import Testing

@Test func testQuadraticSieveDivision() {
  for modulus in [199, 59 * 199, 53 * 59 * 61] {
    for bound in [6, 11, 17, 50] {
      let sieve = QuadraticSieve<Int>(modulus: modulus, bound: bound)
      for (start, count) in [(0, 10), (modulus / 2, modulus), (13, 100)] {
        var actual = sieve.createBlock(start: start, count: count)
        var expected = actual
        sieve.divide(block: &actual)
        naiveDivide(sieve: sieve, block: &expected)
        #expect(actual.remaining == expected.remaining)
      }
    }
  }
}

func naiveDivide(sieve: QuadraticSieve<Int>, block: inout QuadraticSieve<Int>.SieveBlock) {
  for prime in sieve.basisPrimes {
    for i in 0..<block.count {
      while block.remaining[i] % prime == 0 {
        block.remaining[i] /= prime
      }
    }
  }
}
