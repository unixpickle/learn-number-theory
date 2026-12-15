public protocol FieldElement: Equatable, Hashable {
  var isZero: Bool { get }
  var isOne: Bool { get }
  static func * (lhs: Self, rhs: Self) -> Self
  static func + (lhs: Self, rhs: Self) -> Self
  static func - (lhs: Self, rhs: Self) -> Self
  static func / (lhs: Self, rhs: Self) -> Self
}

public struct FiniteField<F: FieldElement> {
  public let elements: [F]
  public let zero: F
  public let one: F

  public init(elements: [F], zero: F, one: F) {
    self.elements = elements
    self.zero = zero
    self.one = one
  }
}
