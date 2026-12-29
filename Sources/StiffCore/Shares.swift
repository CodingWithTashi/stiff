import Foundation

/// A typed percentage. Blank is zero; nil if it isn't a whole number of zero or more.
public func percent(_ text: String) -> Int? {
    let text = text.replacingOccurrences(of: "%", with: "").trimmingCharacters(in: .whitespaces)
    if text.isEmpty { return 0 }
    return Int(text).flatMap { $0 >= 0 ? $0 : nil }
}

/// Equal whole percentages that add up to exactly 100.
public func equalPercents(count: Int) -> [Int] {
    (0..<count).map { 100 / count + ($0 < 100 % count ? 1 : 0) }
}

/// How long each window stays up per visit, so the time over a full round follows the percentages
/// and the windows average `average` seconds. A zero is left out of the round.
public func secondsPerVisit(percents: [Int], average: TimeInterval) -> [TimeInterval] {
    let shown = percents.filter { $0 > 0 }
    guard let smallest = shown.min() else { return percents.map { _ in 0 } }
    let total = Double(shown.reduce(0, +))
    // Lengthens the whole round rather than bending the shares when one would get under 5 seconds.
    let round = max(average * Double(shown.count), 5 * total / Double(smallest))
    return percents.map { round * Double($0) / total }
}
