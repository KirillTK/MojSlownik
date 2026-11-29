import XCTest
@testable import MojSlownik

@MainActor
final class CatalogUndoControllerTests: XCTestCase {
    private typealias F = CatalogFixtures

    /// A sleeper the test resumes by hand, one continuation per call.
    private final class Sleeper {
        private(set) var durations: [Duration] = []
        private var continuations: [CheckedContinuation<Void, Never>] = []
        func sleep(_ duration: Duration) async throws {
            durations.append(duration)
            await withCheckedContinuation { continuations.append($0) }
        }
        func resume(_ index: Int) { continuations[index].resume() }
        var count: Int { continuations.count }
    }

    private var committed: [String] = []
    private var failNext = false
    private let sleeper = Sleeper()
    private var voiceOver = false

    private func makeController(window: Duration = .seconds(4)) -> CatalogUndoController {
        CatalogUndoController(window: window, isVoiceOverRunning: { self.voiceOver },
                              sleep: { try await self.sleeper.sleep($0) },
                              commit: { entry in
            if self.failNext { throw RepositoryFakeError.forced }
            self.committed.append(entry.id)
        })
    }

    /// Lets the controller's timer task reach its sleep call.
    private func settle(_ expectedSleeps: Int) async {
        for _ in 0..<200 where sleeper.count < expectedSleeps { await Task.yield() }
        XCTAssertEqual(sleeper.count, expectedSleeps)
    }

    private func drain() async { for _ in 0..<50 { await Task.yield() } }

    func testTimerCommitsOnceAndHidesTheBanner() async {
        let controller = makeController()
        controller.markKnown(F.entry("a"))
        XCTAssertEqual(controller.bannerEntry?.id, "a")
        await settle(1)
        XCTAssertEqual(sleeper.durations, [.seconds(4)])
        sleeper.resume(0)
        await drain()
        XCTAssertEqual(committed, ["a"])
        XCTAssertNil(controller.bannerEntry)
        controller.commitPending()
        XCTAssertEqual(committed, ["a"], "committing again is a no-op")
    }

    func testAnotherKnownCommitsThePreviousAtOnceAndAStaleTimerNeverCommitsTheNewOne() async {
        let controller = makeController()
        controller.markKnown(F.entry("a"))
        await settle(1)
        controller.markKnown(F.entry("b"))
        XCTAssertEqual(committed, ["a"], "A is committed immediately")
        XCTAssertEqual(controller.bannerEntry?.id, "b")
        await settle(2)
        sleeper.resume(0)           // A's old timer wakes up
        await drain()
        XCTAssertEqual(committed, ["a"], "A's timer must not commit B")
        XCTAssertEqual(controller.bannerEntry?.id, "b")
        sleeper.resume(1)
        await drain()
        XCTAssertEqual(committed, ["a", "b"])
    }

    func testUndoReturnsTheEntryWritesNothingAndANilAfterACommit() async {
        let controller = makeController()
        controller.markKnown(F.entry("a"))
        await settle(1)
        XCTAssertEqual(controller.undo()?.id, "a")
        XCTAssertNil(controller.bannerEntry)
        sleeper.resume(0)
        await drain()
        XCTAssertEqual(committed, [], "an undone entry is never written")
        XCTAssertNil(controller.undo())

        controller.markKnown(F.entry("b"))
        controller.commitPending()
        XCTAssertNil(controller.undo(), "nothing to undo after the commit")
        XCTAssertEqual(committed, ["b"])
    }

    func testCommitPendingForDisappearAndScenePhaseIsIdempotent() {
        let controller = makeController()
        controller.markKnown(F.entry("a"))
        controller.commitPending()
        controller.commitPending()
        XCTAssertEqual(committed, ["a"])
        XCTAssertNil(controller.bannerEntry)
        controller.markKnown(F.entry("b"))
        controller.dismissBanner()
        XCTAssertEqual(committed, ["a", "b"])
    }

    func testACommitErrorIsReported() {
        let controller = makeController()
        failNext = true
        controller.markKnown(F.entry("a"))
        controller.commitPending()
        XCTAssertNotNil(controller.lastError)
        controller.clearError()
        XCTAssertNil(controller.lastError)
    }

    func testVoiceOverGetsTheLongerWindow() async {
        voiceOver = true
        let controller = makeController()
        controller.markKnown(F.entry("a"))
        await settle(1)
        XCTAssertEqual(sleeper.durations, [.seconds(10)])
        sleeper.resume(0)
        await drain()
    }

    func testAnInjectedLongWindowIsKeptEvenWithVoiceOver() async {
        voiceOver = true
        let controller = makeController(window: .seconds(120))
        controller.markKnown(F.entry("a"))
        await settle(1)
        XCTAssertEqual(sleeper.durations, [.seconds(120)])
        controller.undo()
        sleeper.resume(0)
        await drain()
    }
}
