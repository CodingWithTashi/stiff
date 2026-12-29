/// The next chosen window that is open, in the chosen order, wrapping around.
/// Nil when there is nothing else to show.
public func nextWindow<Window: Equatable>(after current: Window?, chosen: [Window], open: [Window]) -> Window? {
    let start = current.flatMap(chosen.firstIndex(of:)).map { $0 + 1 } ?? 0
    return (chosen[start...] + chosen[..<start]).first { $0 != current && open.contains($0) }
}
