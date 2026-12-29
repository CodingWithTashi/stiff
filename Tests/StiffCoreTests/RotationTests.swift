import Foundation
import Testing
@testable import StiffCore

@Test func showsTheChosenWindowsInOrderAndStartsOver() {
    var current: String?
    var shown: [String] = []
    for _ in 0..<5 {
        current = nextWindow(after: current, chosen: ["a", "b", "c"], open: ["c", "x", "a", "b"])
        shown.append(current!)
    }
    #expect(shown == ["a", "b", "c", "a", "b"])
}

@Test func skipsAChosenWindowThatIsNotOpen() {
    #expect(nextWindow(after: "a", chosen: ["a", "b", "c"], open: ["a", "c"]) == "c")
}

@Test func keepsItsPlaceWhenTheCurrentWindowCloses() {
    #expect(nextWindow(after: "b", chosen: ["a", "b", "c"], open: ["a", "c"]) == "c")
}

@Test func staysPutWhenNothingElseIsOpen() {
    #expect(nextWindow(after: "a", chosen: ["a", "b"], open: ["a"]) == nil)
    #expect(nextWindow(after: nil, chosen: ["a"], open: []) == nil)
}

@Test func aSingleChosenWindowIsShownOnce() {
    #expect(nextWindow(after: nil, chosen: ["a"], open: ["a", "b"]) == "a")
    #expect(nextWindow(after: "a", chosen: ["a"], open: ["a", "b"]) == nil)
}
