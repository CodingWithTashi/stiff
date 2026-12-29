import Foundation
import Testing
@testable import StiffCore

@Test func hoursAndMinutesAddUp() {
    #expect(runLength(hours: "3", minutes: "42") == TimeInterval(3 * 3600 + 42 * 60))
}

@Test func blankFieldCountsAsZero() {
    #expect(runLength(hours: "", minutes: "45") == TimeInterval(45 * 60))
    #expect(runLength(hours: "2", minutes: " ") == TimeInterval(2 * 3600))
}

@Test func noTimeOrNonsenseIsRejected() {
    #expect(runLength(hours: "0", minutes: "0") == nil)
    #expect(runLength(hours: "", minutes: "") == nil)
    #expect(runLength(hours: "abc", minutes: "10") == nil)
    #expect(runLength(hours: "1", minutes: "-5") == nil)
}

@Test func secondsPerWindowMustBeAtLeastFive() {
    #expect(secondsEach("45") == TimeInterval(45))
    #expect(secondsEach(" 5 ") == TimeInterval(5))
    #expect(secondsEach("4") == nil)
    #expect(secondsEach("") == nil)
    #expect(secondsEach("abc") == nil)
}
