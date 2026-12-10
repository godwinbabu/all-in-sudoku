import Foundation

/// When the app may ask for an App Store rating (CODESPEC 8.1). Pure, so the rules are testable.
struct ReviewPolicy: Equatable {
    static let firstAskSolves = 3
    static let solvesBetweenAsks = 10
    static let daysBetweenAsks = 90

    var totalSolves: Int
    var lastAskDate: Date?
    var solvesAtLastAsk: Int
    var isNight: Bool
    var showsFirstNight: Bool
    var now: Date

    var shouldAsk: Bool {
        guard !isNight, !showsFirstNight else { return false }
        guard let last = lastAskDate else { return totalSolves >= Self.firstAskSolves }
        let earliest = Calendar.current.date(byAdding: .day, value: Self.daysBetweenAsks, to: last) ?? .distantFuture
        return totalSolves - solvesAtLastAsk >= Self.solvesBetweenAsks && now >= earliest
    }
}
