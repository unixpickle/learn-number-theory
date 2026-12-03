public protocol Integer: SignedInteger where Stride: SignedInteger {
  static func add(_ x: Self, _ y: Self, modulus: Self) -> Self
  static func multiply(_ x: Self, _ y: Self, modulus: Self) -> Self
  func positiveModulus(_ modulus: Self) -> Self

  func randomBelow() -> Self

  /// Compute the ceiling of the square root, only to be called on
  /// non-negative values.
  func ceilSqrt() -> Self

  /// Compute the ceiling of the Nth root for non-negative values.
  func ceilNthRoot(n: Self) -> Self
}

extension Integer {
  public func positiveModulus(_ modulus: Self) -> Self {
    var x = self % modulus
    if x < 0 {
      x = x + modulus
    }
    return x
  }

  public func randomBelow() -> Self {
    if self <= 0 {
      fatalError("cannot create a randomBelow the number \(self)")
    }
    var excess: Self = 1
    var n = self
    while n > Int.max {
      excess *= 2
      n /= 2
    }
    return excess * Self(exactly: (0..<Int(n)).randomElement()!)!
  }
}

extension Integer where Self: FixedWidthInteger {
  public static func add(_ x: Self, _ y: Self, modulus: Self) -> Self {
    let (x, y) = (x.positiveModulus(modulus), y.positiveModulus(modulus))
    let (partial, overflow) = x.addingReportingOverflow(y)
    if !overflow {
      return partial.positiveModulus(modulus)
    }
    return (x - modulus) + y
  }

  public static func multiply(_ x: Self, _ y: Self, modulus: Self) -> Self {
    let (x, y) = (x.positiveModulus(modulus), y.positiveModulus(modulus))
    let (high, low) = x.multipliedFullWidth(by: y)
    let remainder = modulus.dividingFullWidth((high, low)).remainder
    return remainder
  }

  public func ceilSqrt() -> Self {
    ceilNthRoot(n: 2)
  }

  public func ceilNthRoot(n: Self) -> Self {
    if self < 0 {
      fatalError("negative N-th root is unsupported")
    } else if self == 0 || self == 1 {
      return self
    }
    // For now we brute force with overflow-aware binary search.
    var low: Self = 0
    var high = self
    while low + 1 < high {
      let mid = low + (high - low) / 2

      var product = mid
      var carried = false
      for _ in 1..<n {
        let p = product.multipliedFullWidth(by: mid)
        if p.high != 0 {
          // If we overflow in the multiplication, then there's no way
          // this is lower than or equal to the sqrt.
          carried = true
          break
        }
        guard let value = Self(exactly: p.low) else {
          carried = true
          break
        }
        product = value
      }
      if carried {
        high = mid
        continue
      }

      if product == self {
        return mid
      } else if product < self {
        low = mid
      } else {
        high = mid
      }
    }
    return high
  }
}

extension Int: Integer {}
extension Int8: Integer {}
extension Int16: Integer {}
extension Int32: Integer {}
extension Int64: Integer {}

public struct BigInt: Integer {
  // Each digit is in the range [0, 2^32) starting with the least
  // significant digit.
  public let digits: [UInt32]

  /// True for negative values. Zero always has an empty digit array and a false sign.
  public let sign: Bool

  public init(digits: [UInt32], sign: Bool) {
    var digits = digits
    while digits.last == 0 {
      digits.removeLast()
    }
    self.digits = digits
    self.sign = sign && !digits.isEmpty
  }

  public static func + (lhs: BigInt, rhs: BigInt) -> BigInt {
    if lhs.sign == rhs.sign {
      var carry: UInt32 = 0
      var result = [UInt32]()
      for i in 0..<Swift.max(lhs.digits.count, rhs.digits.count) {
        let sum = UInt64(carry) + UInt64(lhs.digit(at: i)) + UInt64(rhs.digit(at: i))
        carry = UInt32(sum / 0x1_0000_0000)
        result.append(UInt32(sum % 0x1_0000_0000))
      }
      if carry != 0 {
        result.append(carry)
      }
      return BigInt(digits: result, sign: lhs.sign)
    } else {
      if lhs.magnitudeIsLess(than: rhs) {
        return BigInt(digits: rhs.subtractMagnitude(lhs), sign: rhs.sign)
      }
      return BigInt(digits: lhs.subtractMagnitude(rhs), sign: lhs.sign)
    }
  }

  public static prefix func - (value: BigInt) -> BigInt {
    BigInt(digits: value.digits, sign: !value.sign)
  }

  public static func - (lhs: BigInt, rhs: BigInt) -> BigInt {
    lhs + (-rhs)
  }

  public static func * (lhs: BigInt, rhs: BigInt) -> BigInt {
    guard !lhs.digits.isEmpty && !rhs.digits.isEmpty else {
      return BigInt(digits: [], sign: false)
    }
    var result = [UInt32](repeating: 0, count: lhs.digits.count + rhs.digits.count)
    for i in lhs.digits.indices {
      var carry: UInt64 = 0
      for j in rhs.digits.indices {
        // The product, existing digit, and carry together fit in UInt64.
        let product =
          UInt64(lhs.digits[i]) * UInt64(rhs.digits[j])
          + UInt64(result[i + j]) + carry
        result[i + j] = UInt32(product % 0x1_0000_0000)
        carry = product / 0x1_0000_0000
      }
      result[i + rhs.digits.count] = UInt32(carry)
    }
    return BigInt(digits: result, sign: lhs.sign != rhs.sign)
  }

  /// Divides with truncation toward zero. The divisor must be nonzero.
  public static func / (lhs: BigInt, rhs: BigInt) -> BigInt {
    lhs.quotientAndRemainder(dividingBy: rhs).quotient
  }

  /// The remainder has the dividend's sign, unless it is zero.
  public static func % (lhs: BigInt, rhs: BigInt) -> BigInt {
    lhs.quotientAndRemainder(dividingBy: rhs).remainder
  }

  public static func == (lhs: BigInt, rhs: BigInt) -> Bool {
    lhs.sign == rhs.sign && lhs.digits == rhs.digits
  }

  public static func < (lhs: BigInt, rhs: BigInt) -> Bool {
    if lhs.sign != rhs.sign {
      return lhs.sign
    }
    return lhs.sign ? rhs.magnitudeIsLess(than: lhs) : lhs.magnitudeIsLess(than: rhs)
  }

  private func digit(at index: Int) -> UInt32 {
    index < digits.count ? digits[index] : 0
  }

  private func magnitudeIsLess(than other: BigInt) -> Bool {
    if digits.count != other.digits.count {
      return digits.count < other.digits.count
    }
    return digits.reversed().lexicographicallyPrecedes(other.digits.reversed())
  }

  // Requires self's magnitude to be at least other's magnitude.
  private func subtractMagnitude(_ other: BigInt) -> [UInt32] {
    var result = [UInt32]()
    var borrow: Int64 = 0
    for i in digits.indices {
      var difference = Int64(digits[i]) - Int64(other.digit(at: i)) - borrow
      borrow = difference < 0 ? 1 : 0
      if difference < 0 {
        difference += 0x1_0000_0000
      }
      result.append(UInt32(difference))
    }
    return result
  }

  public func quotientAndRemainder(dividingBy divisor: BigInt) -> (
    quotient: BigInt, remainder: BigInt
  ) {
    precondition(!divisor.digits.isEmpty, "Division by zero")
    if magnitudeIsLess(than: divisor) {
      return (BigInt(digits: [], sign: false), self)
    }

    // Knuth's Algorithm D in base 2^32. Normalize so the divisor's top
    // digit is at least half the base, bounding quotient-estimate corrections.
    let base: UInt64 = 0x1_0000_0000
    let n = divisor.digits.count
    let shift = divisor.digits[n - 1].leadingZeroBitCount
    // Array slices would copy on mutation while sharing storage. Borrow two
    // disjoint, zero-based buffer views instead, keeping one scratch allocation.
    var scratch = [UInt32](repeating: 0, count: n + digits.count + 1)
    return scratch.withUnsafeMutableBufferPointer { buffer in
      let v = UnsafeMutableBufferPointer(rebasing: buffer[..<n])
      let u = UnsafeMutableBufferPointer(rebasing: buffer[n...])
      var carry: UInt64 = 0
      for i in v.indices {
        let shifted = (UInt64(divisor.digits[i]) << shift) | carry
        v[i] = UInt32(truncatingIfNeeded: shifted)
        carry = shifted >> 32
      }
      carry = 0
      for i in digits.indices {
        let shifted = (UInt64(digits[i]) << shift) | carry
        u[i] = UInt32(truncatingIfNeeded: shifted)
        carry = shifted >> 32
      }
      u[digits.count] = UInt32(carry)

      let top = UInt64(v[n - 1])
      var quotient = [UInt32](repeating: 0, count: digits.count - n + 1)
      for j in quotient.indices.reversed() {
        let high = UInt64(u[j + n])
        let low = UInt64(u[j + n - 1])
        var estimate: UInt64
        var residual: UInt64
        if high == top {
          // The two-digit estimate can exceed one digit; cap it at base - 1.
          estimate = base - 1
          residual = low + top
        } else {
          let numerator = high * base + low
          estimate = numerator / top
          residual = numerator % top
        }
        // A one-digit divisor uses the same loop, with an exact estimate.
        if n > 1 {
          while residual < base
            && estimate * UInt64(v[n - 2]) > residual * base + UInt64(u[j + n - 2])
          {
            estimate -= 1
            residual += top
          }
        }

        // Subtract estimate * v in place. Each product plus borrow fits in UInt64.
        var borrow: UInt64 = 0
        for i in 0..<n {
          let product = estimate * UInt64(v[i]) + borrow
          let digit = UInt64(u[j + i])
          let productLow = product & (base - 1)
          u[j + i] = UInt32(truncatingIfNeeded: digit &- productLow)
          borrow = (product >> 32) + (digit < productLow ? 1 : 0)
        }
        let negative = UInt64(u[j + n]) < borrow
        u[j + n] = UInt32(truncatingIfNeeded: UInt64(u[j + n]) &- borrow)
        if negative {
          // The estimate was still one too large. Decrement and add v back.
          estimate -= 1
          carry = 0
          for i in 0..<n {
            let sum = UInt64(u[j + i]) + UInt64(v[i]) + carry
            u[j + i] = UInt32(truncatingIfNeeded: sum)
            carry = sum >> 32
          }
          u[j + n] = UInt32(truncatingIfNeeded: UInt64(u[j + n]) + carry)
        }
        quotient[j] = UInt32(estimate)
      }

      // Undo normalization on the remaining low n digits.
      var remainder = [UInt32](repeating: 0, count: n)
      for i in remainder.indices {
        remainder[i] = UInt32(
          truncatingIfNeeded: (UInt64(u[i]) >> shift) | (UInt64(u[i + 1]) << (32 - shift)))
      }
      return (
        BigInt(digits: quotient, sign: sign != divisor.sign),
        BigInt(digits: remainder, sign: sign)
      )
    }
  }

  public typealias Magnitude = BigInt
  public typealias Stride = BigInt
  public typealias IntegerLiteralType = Int64
  public typealias Words = [UInt]

  public init(integerLiteral value: Int64) {
    self.init(value)
  }

  public init<T: BinaryInteger>(_ source: T) {
    if let source = source as? BigInt {
      self = source
    } else {
      self.init(magnitudeWords: Array(source.magnitude.words), sign: source < 0)
    }
  }

  public init?<T: BinaryInteger>(exactly source: T) {
    self.init(source)
  }

  public init<T: BinaryInteger>(clamping source: T) {
    self.init(source)
  }

  public init<T: BinaryInteger>(truncatingIfNeeded source: T) {
    self.init(source)
  }

  /// Converts a finite floating-point value, rounding toward zero.
  public init<T: BinaryFloatingPoint>(_ source: T) {
    precondition(source.isFinite, "Cannot convert a non-finite value to BigInt")
    var value = source.magnitude.rounded(.towardZero)
    var digits = [UInt32]()
    // Extract bits directly so conversion also works beyond machine-integer
    // limits and for floating-point types with a small exponent range.
    while value != 0 {
      var digit: UInt32 = 0
      for bit in 0..<32 {
        if value.truncatingRemainder(dividingBy: 2) != 0 {
          digit |= UInt32(1) << bit
        }
        value = (value / 2).rounded(.towardZero)
      }
      digits.append(digit)
    }
    self.init(digits: digits, sign: source.sign == .minus)
  }

  public init?<T: BinaryFloatingPoint>(exactly source: T) {
    guard source.isFinite && source.rounded(.towardZero) == source else {
      return nil
    }
    self.init(source)
  }

  public var magnitude: BigInt {
    BigInt(digits: digits, sign: false)
  }

  /// The minimum two's-complement width, including a sign bit (one bit for zero).
  public var bitWidth: Int {
    guard let last = digits.last else { return 1 }
    let magnitudeWidth = (digits.count - 1) * 32 + 32 - last.leadingZeroBitCount
    // Negative powers of two need no additional sign bit.
    return magnitudeWidth + (sign && trailingZeroBitCount == magnitudeWidth - 1 ? 0 : 1)
  }

  public var trailingZeroBitCount: Int {
    for (i, digit) in digits.enumerated() where digit != 0 {
      return i * 32 + digit.trailingZeroBitCount
    }
    return bitWidth
  }

  /// Little-endian two's-complement words, sign-extended through the last word.
  public var words: [UInt] {
    let digitsPerWord = UInt.bitWidth / 32
    var result = [UInt](repeating: 0, count: (bitWidth - 1) / UInt.bitWidth + 1)
    for (i, digit) in digits.enumerated() {
      result[i / digitsPerWord] |= UInt(digit) << ((i % digitsPerWord) * 32)
    }
    if sign {
      Self.negateWords(&result)
    }
    return result
  }

  public func distance(to other: BigInt) -> BigInt {
    other - self
  }

  public func advanced(by n: BigInt) -> BigInt {
    self + n
  }

  public static func += (lhs: inout BigInt, rhs: BigInt) {
    lhs = lhs + rhs
  }

  public static func -= (lhs: inout BigInt, rhs: BigInt) {
    lhs = lhs - rhs
  }

  public static func *= (lhs: inout BigInt, rhs: BigInt) {
    lhs = lhs * rhs
  }

  public static func /= (lhs: inout BigInt, rhs: BigInt) {
    lhs = lhs / rhs
  }

  public static func %= (lhs: inout BigInt, rhs: BigInt) {
    lhs = lhs % rhs
  }

  public static prefix func ~ (value: BigInt) -> BigInt {
    -value - 1
  }

  public static func &= (lhs: inout BigInt, rhs: BigInt) {
    lhs = lhs.bitwise(rhs, &)
  }

  public static func |= (lhs: inout BigInt, rhs: BigInt) {
    lhs = lhs.bitwise(rhs, |)
  }

  public static func ^= (lhs: inout BigInt, rhs: BigInt) {
    lhs = lhs.bitwise(rhs, ^)
  }

  public static func <<= <RHS: BinaryInteger>(lhs: inout BigInt, rhs: RHS) {
    lhs = lhs.shifted(by: rhs, left: true)
  }

  public static func >>= <RHS: BinaryInteger>(lhs: inout BigInt, rhs: RHS) {
    lhs = lhs.shifted(by: rhs, left: false)
  }

  private init(magnitudeWords: [UInt], sign: Bool) {
    var digits = [UInt32]()
    for word in magnitudeWords {
      for offset in stride(from: 0, to: UInt.bitWidth, by: 32) {
        digits.append(UInt32(truncatingIfNeeded: word >> offset))
      }
    }
    self.init(digits: digits, sign: sign)
  }

  private static func negateWords(_ words: inout [UInt]) {
    var carry = true
    for i in words.indices {
      let sum = (~words[i]).addingReportingOverflow(carry ? 1 : 0)
      words[i] = sum.partialValue
      carry = sum.overflow
    }
  }

  private func bitwise(_ other: BigInt, _ operation: (UInt, UInt) -> UInt) -> BigInt {
    let lhs = words
    let rhs = other.words
    var result = [UInt]()
    for i in 0..<Swift.max(lhs.count, rhs.count) {
      let a = i < lhs.count ? lhs[i] : (sign ? UInt.max : 0)
      let b = i < rhs.count ? rhs[i] : (other.sign ? UInt.max : 0)
      result.append(operation(a, b))
    }
    let negative = result.last! >> (UInt.bitWidth - 1) != 0
    if negative {
      Self.negateWords(&result)
    }
    return BigInt(magnitudeWords: result, sign: negative)
  }

  private func shifted<RHS: BinaryInteger>(by count: RHS, left: Bool) -> BigInt {
    guard !digits.isEmpty else { return self }
    let left = count < 0 ? !left : left
    guard let amount = Int(exactly: count.magnitude) else {
      precondition(!left, "Shift count is too large to represent in memory")
      return sign ? -1 : 0
    }
    let wholeDigits = amount / 32
    let bits = amount % 32
    if left {
      var result = [UInt32](repeating: 0, count: wholeDigits)
      var carry: UInt64 = 0
      for digit in digits {
        let shifted = (UInt64(digit) << bits) | carry
        result.append(UInt32(truncatingIfNeeded: shifted))
        carry = shifted >> 32
      }
      if carry != 0 {
        result.append(UInt32(carry))
      }
      return BigInt(digits: result, sign: sign)
    }

    guard amount < bitWidth else { return sign ? -1 : 0 }
    var result = Array(digits.dropFirst(wholeDigits))
    var carry: UInt32 = 0
    for i in result.indices.reversed() {
      let digit = result[i]
      result[i] = (digit >> bits) | carry
      carry = UInt32(truncatingIfNeeded: UInt64(digit) << (32 - bits))
    }
    var magnitude = BigInt(digits: result, sign: false)
    // Arithmetic right shift rounds negative values down, unlike division.
    if sign && amount > trailingZeroBitCount {
      magnitude += 1
    }
    return sign ? -magnitude : magnitude
  }

  public static func add(_ x: Self, _ y: Self, modulus: Self) -> Self {
    return (x + y) % modulus
  }

  public static func multiply(_ x: Self, _ y: Self, modulus: Self) -> Self {
    return (x * y) % modulus
  }

  public func ceilSqrt() -> Self {
    ceilNthRoot(n: 2)
  }

  public func ceilNthRoot(n: Self) -> Self {
    if self < 0 {
      fatalError("negative N-th root is unsupported")
    } else if self == 0 || self == 1 {
      return self
    }
    var low: Self = 0
    var high = self
    while low + 1 < high {
      let mid = low + (high - low) / 2
      var product = mid
      for _ in 1..<n {
        product *= mid
      }
      if product == self {
        return mid
      } else if product < self {
        low = mid
      } else {
        high = mid
      }
    }
    return high
  }
}
