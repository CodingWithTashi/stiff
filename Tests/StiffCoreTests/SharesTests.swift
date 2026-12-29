import Foundation
import Testing
@testable import StiffCore

@Test func readsAPercentage() {
    #expect(percent("30") == 30)
    #expect(percent(" 20% ") == 20)
    #expect(percent("") == 0)
    #expect(percent("-5") == nil)
    #expect(percent("abc") == nil)
}

@Test func equalPercentagesAlwaysAddUpToAHundred() {
    #expect(equalPercents(count: 4) == [25, 25, 25, 25])
    #expect(equalPercents(count: 3) == [34, 33, 33])
    #expect(equalPercents(count: 0) == [])
}

@Test func equalSharesKeepTheAverageTimePerWindow() {
    #expect(secondsPerVisit(percents: [25, 25, 25, 25], average: 45) == [45, 45, 45, 45])
}

@Test func timeFollowsThePercentages() {
    #expect(secondsPerVisit(percents: [30, 20, 50], average: 60) == [54, 36, 90])
}

@Test func percentagesThatDoNotAddUpAreScaled() {
    #expect(secondsPerVisit(percents: [30, 10], average: 40) == [60, 20])
}

@Test func zeroPercentIsLeftOutAndDoesNotCountTowardsTheAverage() {
    #expect(secondsPerVisit(percents: [50, 0, 50], average: 45) == [45, 0, 45])
    #expect(secondsPerVisit(percents: [0, 0], average: 45) == [0, 0])
}

@Test func aTinyShareStillGetsFiveSecondsWithoutDistortingTheOthers() {
    let seconds = secondsPerVisit(percents: [1, 99], average: 45)
    #expect(abs(seconds[0] - 5) < 0.001)
    #expect(abs(seconds[1] - 495) < 0.001)
}
