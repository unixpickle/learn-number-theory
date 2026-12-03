import Foundation

public struct QuadraticSieve<I: Integer> {
  public typealias Relation = (z: I, Q: I)

  /// A block of integers which originally started as
  ///
  ///     x_i = (i + start + delta)^2 - modulus
  ///
  /// The remaining numbers after dividing out prime powers are stored.
  public struct SieveBlock {
    public var count: Int { remaining.count }
    public var start: I
    public var initial: [I]  // the initial (i+start+delta)^2 - modulus values
    public var remaining: [I]  // initial values after dividing basis primes

    /// Relations assumes the block has been sieved, and returns the resulting
    /// relations where Q(z) is smooth.
    public func relations() -> [Relation] {
      zip(initial, remaining).enumerated().compactMap { (i, nums) in
        let (initial, remaining) = nums
        if remaining == 1 {
          return (z: I(exactly: i)! + start, Q: initial)
        } else {
          return nil
        }
      }
    }
  }

  public let modulus: I
  public let delta: I  // ceil(sqrt(modulus))
  public let bound: Int
  public let basisPrimes: [Int]
  public let basisPrimeSqrts: [Int: Int]

  public init(modulus: I, bound: Int? = nil) {
    self.modulus = modulus
    self.delta = modulus.ceilSqrt()
    self.bound = bound ?? defaultBound(modulus)

    // We only use primes that could ever divide x^2 - N, which means
    // only primes which have a square-root.
    let allPrimes = listPrimes(upTo: self.bound)
    let primesWithSqrts = allPrimes.compactMap { prime in
      if let value = ModPrime(value: modulus, modulus: I(exactly: prime)!).sqrt()?.value {
        (prime, Int(value))
      } else {
        nil
      }
    }
    basisPrimes = primesWithSqrts.map { $0.0 }
    basisPrimeSqrts = Dictionary(uniqueKeysWithValues: primesWithSqrts)
  }

  /// Run attempts to run the full pipeline, including preCheck(), to find a
  /// factor of the modulus.
  public func run(blockSize: I? = nil) -> I? {
    if let x = preCheck() {
      return x
    }
    let relations = findRelations(start: 0, blockSize: blockSize ?? I(exactly: bound * 128)!)
    return findFactor(relations: relations)
  }

  /// Before running the sieve, we must check two things:
  ///
  ///     1. the basis doesn't divide the value
  ///     2. the value isn't a power of a prime
  ///
  /// If we find a factor from one of those two checks, returns it.
  public func preCheck() -> I? {
    for prime in basisPrimes {
      if modulus % I(exactly: prime)! == 0 {
        return I(exactly: prime)
      }
    }

    var n: I = 2
    while true {
      let root = modulus.ceilNthRoot(n: n)
      if modulus % root == 0 && root < modulus {
        return root
      }
      if root == 2 {
        break
      }
      n += 1
    }

    return nil
  }

  /// Enumerate and sieve blocks until enough relations have been found.
  public func findRelations(start: I, blockSize: I, target: Int? = nil) -> [Relation] {
    var i = start
    var result = [Relation]()
    while result.count < (target ?? basisPrimes.count + 20) {
      var block = createBlock(start: i, count: blockSize)
      divide(block: &block)
      for relation in block.relations() {
        assert(
          ModInt(value: relation.z + delta, modulus: modulus).pow(2)
            == ModInt(value: relation.Q, modulus: modulus)
        )
        result.append(relation)
      }
      i += blockSize
    }
    return result
  }

  /// Using the discovered relations, search for a factor.
  public func findFactor(relations: [Relation]) -> I? {
    let modDelta = ModInt(value: delta, modulus: modulus)

    let columns: [BitVector] = relations.map { relation in
      BitVector(bits: factorize(smooth: relation.Q).map { $0 % 2 == 1 })
    }
    let nullSpace = nullSpaceMod2(columns: columns)
    for nullVec in nullSpace {
      var totalFactors = [Int](repeating: 0, count: basisPrimes.count)
      var zProduct = ModInt(value: 1, modulus: modulus)
      for (relation, flag) in zip(relations, nullVec) {
        if flag {
          let fac = factorize(smooth: relation.Q)
          for (i, x) in fac.enumerated() {
            totalFactors[i] += x
          }
          zProduct = zProduct * (ModInt(value: relation.z, modulus: modulus) + modDelta)
        }
      }
      assert(totalFactors.allSatisfy { $0 % 2 == 0 }, "null space combination was not even")

      // Compute sqrt(Q) mod modulus
      var sqrtQ = ModInt(value: 1, modulus: modulus)
      for (prime, exponent) in zip(basisPrimes, totalFactors) {
        sqrtQ = sqrtQ * ModInt(value: I(exactly: prime)!, modulus: modulus).pow(exponent / 2)
      }

      if sqrtQ != zProduct && sqrtQ != -zProduct {
        assert(
          sqrtQ.pow(2) == zProduct.pow(2),
          "\(sqrtQ.value)^2 != \(zProduct.value)^2 (mod \(modulus))"
        )
        // We should get a factor from the difference.
        let diff = abs(sqrtQ.value - zProduct.value)
        let factor = gcd(diff, modulus)
        assert(factor != 1, "diff is \(diff) and modulus is \(modulus)")
        return factor
      }
    }
    return nil
  }

  /// Compute the smooth factorization of the (assumed smooth) number,
  /// returning the exponents for each basis prime in order.
  public func factorize(smooth: I) -> [Int] {
    var smooth = smooth
    return basisPrimes.map { prime in
      var n = 0
      let primeI = I(exactly: prime)!
      while true {
        let (quotient, remainder) = smooth.quotientAndRemainder(dividingBy: primeI)
        if remainder != 0 {
          break
        }
        n += 1
        smooth = quotient
      }
      return n
    }
  }

  /// Create a block at a given offset and size.
  public func createBlock(start: I, count: I) -> SieveBlock {
    let arr = stride(from: start, to: start + count, by: 1).map { x in
      return (x + delta) * (x + delta) - modulus
    }
    return SieveBlock(
      start: start,
      initial: arr,
      remaining: arr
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
  private func divideOnePrime(block: inout SieveBlock, prime: Int) {
    let primeI = I(exactly: prime)!
    assert(modulus % primeI != 0, "prime \(prime) already divides modulus \(modulus)")
    let sqrtValue = basisPrimeSqrts[prime]!

    // Our block starts at block.start + delta, and we want to go in strides of
    // p and hit both sqrtValue and -sqrtValue.
    let startOffset = Int(I.add(block.start, delta, modulus: I(exactly: prime)!))
    let end = block.count
    var i = -startOffset

    while i < end {
      for offset in (prime == 2 ? [sqrtValue] : [sqrtValue, prime - sqrtValue]) {
        let x = i + offset
        if x < 0 || x >= end {
          continue
        }
        let idx = Int(x)
        while true {
          let (quotient, remainder) = block.remaining[idx].quotientAndRemainder(
            dividingBy: primeI
          )
          if remainder != 0 {
            break
          }
          block.remaining[idx] = quotient
        }
      }
      i += prime
    }
  }
}

private func defaultBound<I: Integer>(_ modulus: I) -> Int {
  var bitLength = 0
  var m = modulus
  while m > 0 {
    m /= 2
    bitLength += 1
  }
  let logN = Double(bitLength) * log(2.0)
  return Int(max(100, ceil(exp(0.5 * sqrt(logN * log(logN))))))
}
