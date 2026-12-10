import XCTest
@testable import PureSudoku

final class ReviewPolicyTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    private func policy(solves: Int, last: Date? = nil, atLast: Int = 0, night: Bool = false, firstNight: Bool = false) -> ReviewPolicy {
        ReviewPolicy(totalSolves: solves, lastAskDate: last, solvesAtLastAsk: atLast, isNight: night,
                     showsFirstNight: firstNight, now: now)
    }

    private func daysAgo(_ days: Int) -> Date { Calendar.current.date(byAdding: .day, value: -days, to: now)! }

    func testFirstAskWaitsForThirdSolve() {
        XCTAssertFalse(policy(solves: 2).shouldAsk)
        XCTAssertTrue(policy(solves: 3).shouldAsk)
    }

    func testNeverAtNightOrInFirstNight() {
        XCTAssertFalse(policy(solves: 5, night: true).shouldAsk)
        XCTAssertFalse(policy(solves: 5, firstNight: true).shouldAsk)
        XCTAssertTrue(policy(solves: 5, night: false).shouldAsk)
    }

    func testLaterAskNeedsTenSolvesAndNinetyDays() {
        XCTAssertFalse(policy(solves: 12, last: daysAgo(200), atLast: 3).shouldAsk, "only 9 more solves")
        XCTAssertFalse(policy(solves: 13, last: daysAgo(89), atLast: 3).shouldAsk, "too soon")
        XCTAssertTrue(policy(solves: 13, last: daysAgo(90), atLast: 3).shouldAsk)
        XCTAssertFalse(policy(solves: 13, last: daysAgo(90), atLast: 3, night: true).shouldAsk)
    }

    @MainActor func testControllerRecordsTheAskAndDoesNotRepeat() {
        let (controller, _) = makeTestController()
        controller.updateSettings { $0.appearance = .light; $0.nightAfterDark = false }
        controller.updateStats { $0.totalPuzzlesSolved = 3 }
        controller.updateSettings { $0.appearance = .night }
        XCTAssertFalse(controller.takeReviewRequest(), "Night blocks it and leaves it for later")
        controller.updateSettings { $0.appearance = .light }
        XCTAssertTrue(controller.takeReviewRequest())
        XCTAssertEqual(controller.stats.solvesAtLastReviewRequest, 3)
        XCTAssertFalse(controller.takeReviewRequest())
    }

    @MainActor func testNoAskWhenTheCooldownCannotBeSaved() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        func launch() -> AppController {
            AppController(persistence: PersistenceManager(directory: dir),
                          imageStore: ImportedImageStore(directory: dir.appendingPathComponent("ImportedImages")))
        }
        let controller = launch()
        controller.updateSettings { $0.appearance = .light; $0.nightAfterDark = false }
        controller.updateStats { $0.totalPuzzlesSolved = 3 }
        let statsFile = dir.appendingPathComponent("stats.json")
        try FileManager.default.removeItem(at: statsFile)
        try FileManager.default.createDirectory(at: statsFile, withIntermediateDirectories: true) // blocks the save
        XCTAssertFalse(controller.takeReviewRequest(), "no ask while the cooldown cannot be saved")
        XCTAssertNil(controller.stats.lastReviewRequestDate, "still due once saving works")
        try FileManager.default.removeItem(at: statsFile)
        XCTAssertTrue(controller.takeReviewRequest())
        let relaunched = launch()
        XCTAssertEqual(relaunched.stats.solvesAtLastReviewRequest, 3)
        XCTAssertFalse(relaunched.takeReviewRequest(), "the saved cooldown survives a relaunch")
    }

    func testStatsRoundTripAndOldFileDecodes() throws {
        var stats = Stats()
        stats.lastReviewRequestDate = now
        stats.solvesAtLastReviewRequest = 3
        XCTAssertEqual(try JSONDecoder().decode(Stats.self, from: JSONEncoder().encode(stats)), stats)

        let old = """
        {"streakDays":1,"bestTimes":[],"puzzlesSolved":[],"totalPuzzlesSolved":4,"totalTimeSeconds":9}
        """
        let decoded = try JSONDecoder().decode(Stats.self, from: Data(old.utf8))
        XCTAssertNil(decoded.lastReviewRequestDate)
        XCTAssertEqual(decoded.solvesAtLastReviewRequest, 0)
        XCTAssertEqual(decoded.totalPuzzlesSolved, 4)
    }
}
