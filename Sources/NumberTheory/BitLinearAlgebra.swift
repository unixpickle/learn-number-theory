/// Find null space vectors of a matrix with entries in the field Z/2Z, given
/// the columns of the matrix. Returns vectors where the number of bits matches
/// the number of provided vectors.
public func nullSpaceMod2(columns: [BitVector]) -> [BitVector] {
  let rowCount = columns[0].count

  // For each column post-elimination, this is the linear combination of the
  // basis that it represents.
  // It starts as the identity, but gets permuted and combined.
  var combinations = (0..<columns.count).map { BitVector(count: columns.count, trueAt: $0) }
  var columns = columns

  var columnsUsed = 0
  for row in 0..<min(columns.count, rowCount) {
    // Find the first vector which has an entry set here below all of the
    // previous columns.
    guard let pivot = (columnsUsed..<columns.count).first(where: { columns[$0][row] }) else {
      // There is no pivot for this row, i.e. it's already fully eliminated.
      continue
    }
    (columns[columnsUsed], columns[pivot]) = (columns[pivot], columns[columnsUsed])
    (combinations[columnsUsed], combinations[pivot]) = (
      combinations[pivot], combinations[columnsUsed]
    )

    let eliminationColumn = columns[columnsUsed]
    let eliminationCombination = combinations[columnsUsed]

    columnsUsed += 1

    for nextIdx in columnsUsed..<columns.count {
      if columns[nextIdx][row] {
        columns[nextIdx] ^= eliminationColumn
        combinations[nextIdx] ^= eliminationCombination
      }
    }
  }

  return zip(columns, combinations).compactMap { $0.allZero() ? $1 : nil }
}
