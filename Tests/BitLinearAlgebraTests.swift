import NumberTheory
import Testing

@Test func testNullSpaceMod2Simple() {
  #expect(nullSpaceMod2(columns: [[false, true], [true, false]]) == [])
  #expect(nullSpaceMod2(columns: [[false, true], [false, false]]) == [[false, true]])
  #expect(nullSpaceMod2(columns: [[false, true], [false, true]]) == [[true, true]])
  #expect(
    nullSpaceMod2(columns: [[false, true], [true, false], [true, true]]) == [[true, true, true]]
  )
  #expect(
    nullSpaceMod2(columns: [[false, true], [true, false], [false, true]]) == [[true, false, true]]
  )
}

@Test func testNullSpaceMod2Random() {
  for dim in [3, 5, 10] {
    for extra in [0, 1, 2, dim - 1, dim] {
      for _ in 0..<4 {
        let columns: [BitVector] = (0..<(dim + extra)).map { _ in
          BitVector(bits: (0..<dim).map { _ in Bool.random() })
        }
        let nullSpace = nullSpaceMod2(columns: columns)
        #expect(nullSpace.count >= extra)
        for v in nullSpace {
          #expect(!v.allZero())
          var combination = BitVector(count: dim)
          for (i, b) in v.enumerated() {
            if b {
              combination ^= columns[i]
            }
          }
          #expect(combination.allZero())
        }
      }
    }
  }
}
