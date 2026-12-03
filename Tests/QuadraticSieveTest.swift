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

@Test func testQuadraticSievePreCheck() {
  for number in [11 * 15, 199 * 199, 199 * 199 * 199, 199 * 199 * 199 * 199 * 199] {
    let s = QuadraticSieve(modulus: number, bound: 50)
    let x = s.preCheck()
    #expect(x != nil, "pre-check did not find factor")
    if let factor = x {
      #expect(factor > 0 && factor < number && number % factor == 0, "failed to pre-check factor")
    }
  }

  for number in [59 * 199, 199] {
    let s = QuadraticSieve(modulus: number, bound: 50)
    #expect(s.preCheck() == nil)
  }
}

@Test func testQuadraticSieveSimpleFactor() {
  for number in [11 * 15, 119 * 53, 1223 * 199 * 199, 1223 * 1151, 2_147_483_647 * 2_147_483_629] {
    let s = QuadraticSieve(modulus: number)
    let x = s.run()
    #expect(x != nil, "did not find factor for \(number)")
    if let factor = x {
      #expect(factor > 0 && factor < number && number % factor == 0, "failed to find factor")
    }
  }
}

@Test func testQuadraticSieveLargeFactor() {
  let a: BigInt = 4_294_967_311
  let b: BigInt = 4_321_794_299
  let s = QuadraticSieve(modulus: a * b)
  let x = s.run()
  #expect(x != nil, "did not find factor")
  if let factor = x {
    #expect(factor == a || factor == b, "failed to find factor")
  }
}
