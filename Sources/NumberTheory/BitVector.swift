public struct BitVector: ExpressibleByArrayLiteral, Equatable, Sequence {
  public struct BitVectorIterator: IteratorProtocol {
    public typealias Element = Bool

    private var idx: Int = 0
    private let bv: BitVector

    public init(bv: BitVector) {
      self.bv = bv
    }

    public mutating func next() -> Bool? {
      if idx >= bv.count {
        return nil
      }
      let res = bv[idx]
      idx += 1
      return res
    }
  }

  public typealias ArrayLiteralElement = Bool
  public typealias Element = Bool
  public typealias Iterator = BitVectorIterator

  var words: [UInt32]
  public let count: Int

  public init(arrayLiteral: Bool...) {
    self.init(bits: arrayLiteral)
  }

  public init(bits: [Bool]) {
    self.init(count: bits.count)
    for (i, x) in bits.enumerated() {
      self[i] = x
    }
  }

  public init(words: [UInt32], count: Int) {
    precondition(words.count * 32 >= count, "word list isn't long enough for bit count")
    precondition(words.count * 32 - count < 32, "no spare words allowed")
    self.words = words
    self.count = count
  }

  public init(count: Int) {
    self.words = [UInt32](repeating: 0, count: (count + 31) / 32)
    self.count = count
  }

  public init(count: Int, trueAt: Int) {
    self.words = [UInt32](repeating: 0, count: (count + 31) / 32)
    self.count = count
    self[trueAt] = true
  }

  public func allZero() -> Bool {
    return words.allSatisfy { $0 == 0 }
  }

  subscript(idx: Int) -> Bool {
    get {
      assert(idx >= 0 && idx < count)
      return words[idx >> 5] & (1 << (idx & 31)) == 0 ? false : true
    }
    set {
      assert(idx >= 0 && idx < count)
      if newValue {
        words[idx >> 5] |= (1 << (idx & 31))
      } else {
        words[idx >> 5] &= ~(1 << (idx & 31))
      }
    }
  }

  public static func ^= (lhs: inout BitVector, rhs: BitVector) {
    bitOp(&lhs, rhs) { $0 ^ $1 }
  }

  public static func ^ (lhs: BitVector, rhs: BitVector) -> BitVector {
    bitOp(lhs, rhs) { $0 ^ $1 }
  }

  public static func &= (lhs: inout BitVector, rhs: BitVector) {
    bitOp(&lhs, rhs) { $0 & $1 }
  }

  public static func & (lhs: BitVector, rhs: BitVector) -> BitVector {
    bitOp(lhs, rhs) { $0 & $1 }
  }

  public static func |= (lhs: inout BitVector, rhs: BitVector) {
    bitOp(&lhs, rhs) { $0 | $1 }
  }

  public static func | (lhs: BitVector, rhs: BitVector) -> BitVector {
    bitOp(lhs, rhs) { $0 | $1 }
  }

  static func bitOp(_ a: BitVector, _ b: BitVector, op: (UInt32, UInt32) -> UInt32) -> BitVector {
    precondition(a.count == b.count)
    return BitVector(words: zip(a.words, b.words).map(op), count: a.count)
  }

  static func bitOp(_ a: inout BitVector, _ b: BitVector, op: (UInt32, UInt32) -> UInt32) {
    precondition(a.count == b.count)
    for i in 0..<a.words.count {
      a.words[i] = op(a.words[i], b.words[i])
    }
  }

  public func makeIterator() -> BitVectorIterator {
    BitVectorIterator(bv: self)
  }
}
