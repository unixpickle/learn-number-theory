public struct QuadraticSieve<I: Integer> {
  /// A block of integers which originally started as
  ///
  ///     x_i = (i + start + delta)^2 - modulus
  ///
  /// The remaining numbers after dividing out prime powers are stored.
  public struct SieveBlock {
    public var count: Int { remaining.count }
    public var start: I
    public var remaining: [I]  // values, maybe with some primes divided out
  }

  public let modulus: I
  public let delta: I  // ceil(sqrt(modulus))
  public let bound: Int
  public let basisPrimes: [I]

  public init(modulus: I, bound: Int) {
    self.modulus = modulus
    self.delta = modulus.ceilSqrt()
    self.bound = bound
    self.basisPrimes = listPrimes(upTo: bound).map { I(exactly: $0)! }
  }

  /// Create a block at a given offset and size.
  public func createBlock(start: I, count: I) -> SieveBlock {
    return SieveBlock(
      start: start,
      remaining: stride(from: start, to: start + count, by: 1).map { x in
        return (x + delta) * (x + delta) - modulus
      }
    )
  }

  /// Divide goes through all of the basis primes and divides them out of the
  /// block's remaining values.
  public func divide(block: inout SieveBlock) {
    for prime in basisPrimes {
      divideOnePrime(block: &block, prime: prime)
    }
  }

  /// The factors may already have other primes divided out.
  private func divideOnePrime(block: inout SieveBlock, prime: I) {
    assert(modulus % prime != 0, "prime \(prime) already divides modulus \(modulus)")
    guard let sqrtValue = ModPrime(value: modulus, modulus: prime).sqrt()?.value else {
      // This prime cannot ever divide (block.start+delta)^2 - N
      return
    }

    // Our block starts at block.start + delta, and we want to go in strides of
    // p and hit both sqrtValue and -sqrtValue.
    let startOffset = I.add(block.start, delta, modulus: prime)
    let end = I(exactly: block.count)!
    var i = -startOffset

    while i < end {
      for offset in (prime == 2 ? [sqrtValue] : [sqrtValue, prime - sqrtValue]) {
        let x = i + offset
        if x < 0 || x >= end {
          continue
        }
        let idx = Int(x)
        while block.remaining[idx] % prime == 0 {
          block.remaining[idx] /= prime
        }
      }
      i += prime
    }
  }
}
