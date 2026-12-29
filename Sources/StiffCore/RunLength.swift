import Foundation

/// Turns the typed hours and minutes into seconds. A blank field is zero; nil if there is no usable time.
public func runLength(hours: String, minutes: String) -> TimeInterval? {
    func number(_ text: String) -> Int? {
        let text = text.trimmingCharacters(in: .whitespaces)
        return text.isEmpty ? 0 : Int(text)
    }
    guard let hours = number(hours), let minutes = number(minutes), hours >= 0, minutes >= 0 else { return nil }
    let seconds = Double(hours) * 3600 + Double(minutes) * 60
    return seconds > 0 ? seconds : nil
}

/// How long each window stays up; nil unless it is a number of at least 5 seconds.
public func secondsEach(_ text: String) -> TimeInterval? {
    guard let seconds = Int(text.trimmingCharacters(in: .whitespaces)), seconds >= 5 else { return nil }
    return TimeInterval(seconds)
}
