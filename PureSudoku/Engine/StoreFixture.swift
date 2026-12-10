#if DEBUG
import Foundation

/// App Store screenshots only (`-uiTestStoreFixture play|hint|mistake`, DEBUG builds): a fixed Journal,
/// Learn progress, a low Night glow and two fixed games in a throwaway folder, so the shots repeat and
/// the player's own data is never touched. "play" resumes the Medium game; "hint" resumes an Expert
/// board where the next step is a named technique; "mistake" is that board with one note missing a digit.
enum StoreFixture {
    @MainActor
    static func makeController() -> AppController {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("StoreFixture", isDirectory: true)
        try? FileManager.default.removeItem(at: folder)
        let persistence = PersistenceManager(directory: folder)
        let now = Date()
        let fixture = UserDefaults.standard.string(forKey: "uiTestStoreFixture") ?? "play"
        let hint = fixture != "play"
        try? persistence.save(stats(now: now), to: "stats.json")
        try? persistence.save(Settings(glow: 12, glowFloor: 12, calibrated: true, drift: false), to: "settings.json")
        try? persistence.save(LearningFile(progress: learning(now: now)), to: "technique_progress.json")
        try? persistence.save(playGame(now: now.addingTimeInterval(hint ? -3600 : 0)), to: "game_medium.json")
        try? persistence.save(hintGame(now: now.addingTimeInterval(hint ? 0 : -3600), missingNote: fixture == "mistake"), to: "game_expert.json")
        return AppController(persistence: persistence, imageStore: ImportedImageStore(directory: folder.appendingPathComponent("Images")))
    }

    private static func stats(now: Date) -> Stats {
        var stats = Stats(streakDays: 12, lastCompletionDate: Stats.playDay(now), bestTimes: [:],
                          puzzlesSolved: [.easy: 31, .medium: 24, .hard: 15, .expert: 8, .master: 3],
                          importedPuzzlesSolved: 6, totalPuzzlesSolved: 81, totalTimeSeconds: 81 * 16 * 60)
        stats.bestTimes = [.easy: 3 * 60 + 12, .medium: 6 * 60 + 41, .hard: 11 * 60 + 5, .expert: 19 * 60 + 38, .master: 31 * 60 + 24]
        stats.solveTimes = [.easy: [260, 232, 245, 214, 205, 198], .medium: [480, 455, 420, 441, 402, 390],
                            .hard: [900, 840, 780, 810, 745], .expert: [1500, 1410, 1320, 1290], .master: [2100, 1980, 1890]]
        stats.assistedSolves = 9
        let calendar = Calendar.current
        let today = Stats.playDay(now)
        stats.solvedDays = (0..<12).reversed().compactMap { calendar.date(byAdding: .day, value: -$0, to: today) }
        return stats
    }

    /// The first lessons are mastered, so Learn shows what a player ends up with.
    private static func learning(now: Date) -> [String: TechniqueProgress] {
        var progress: [String: TechniqueProgress] = [:]
        for (offset, technique) in Lesson.techniques.prefix(7).enumerated() {
            var entry = TechniqueProgress()
            entry.credits = offset < 5 ? 12 : 4 // five mastered, the rest in progress
            entry.lastSeen = now
            entry.strength = 0.9
            entry.strengthDate = now
            progress[technique.rawValue] = entry
        }
        return progress
    }

    private static func puzzle(_ entry: BundledPuzzles.Entry) -> SudokuPuzzle {
        SudokuPuzzle(id: "store-\(entry.initialGrid.prefix(20))", difficulty: entry.difficulty, initialGrid: entry.initialGrid,
                     solutionGrid: entry.solutionGrid, grade: entry.grade, hasUniqueSolution: true)
    }

    /// Medium, about half solved, with notes in some of the rest.
    private static func playGame(now: Date) -> GameState {
        let entry = BundledPuzzles.puzzles(for: .medium)[0]
        var state = GameState.newGame(for: puzzle(entry), now: now)
        let solution = entry.solutionGrid.sudokuDigits
        var values = entry.initialGrid.sudokuDigits
        for index in 0..<81 where values[index] == 0 && (index * 7) % 10 < 5 {
            values[index] = solution[index]
            state.cells[index].value = solution[index]
        }
        let board = SolverBoard(values: values)
        for index in 0..<81 where values[index] == 0 && index % 3 == 0 {
            state.cells[index].candidates = Set((1...9).filter { board.has($0, at: index) })
        }
        state.elapsedSeconds = 7 * 60 + 18
        return state
    }

    /// The first Expert board where, after the easier steps, the solver reaches a wing or an X-Wing. Every
    /// open cell carries its notes, as a player who had been through the easier steps would.
    private static func hintGame(now: Date, missingNote: Bool = false) -> GameState {
        let (entry, board) = hintBoard()
        var state = GameState.newGame(for: puzzle(entry), now: now)
        for index in 0..<81 where state.cells[index].value == nil {
            if board.values[index] != 0 {
                state.cells[index].value = board.values[index]
            } else {
                state.cells[index].candidates = Set((1...9).filter { board.has($0, at: index) })
            }
        }
        if missingNote, let index = state.cells.firstIndex(where: { $0.candidates.count >= 3 }) {
            state.cells[index].candidates.remove(entry.solutionGrid.sudokuDigits[index])
        }
        state.elapsedSeconds = 14 * 60 + 52
        return state
    }

    /// The puzzle the hint and import shots share, and the board a player would have reached.
    static func hintBoard() -> (entry: BundledPuzzles.Entry, board: SolverBoard) {
        let wanted: Set<Technique> = [.xyWing, .xWing, .skyscraper]
        let solver = LogicalSolver()
        for entry in BundledPuzzles.puzzles(for: .expert) {
            var board = SolverBoard(values: entry.initialGrid.sudokuDigits)
            var steps = 0
            while let step = solver.nextHintStep(board), !wanted.contains(step.technique) {
                board.apply(step)
                steps += 1
            }
            guard solver.nextHintStep(board).map({ wanted.contains($0.technique) }) == true, steps > 20 else { continue }
            return (entry, board)
        }
        let entry = BundledPuzzles.puzzles(for: .expert)[0]
        return (entry, SolverBoard(values: entry.initialGrid.sudokuDigits))
    }
}
#endif
