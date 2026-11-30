import SwiftUI
import XCTest
@testable import MojSlownik

final class ProgressSegmentsBarSegmentTests: XCTestCase {
    func testKnowledgeSegmentsAlwaysIncludeTheNewTrack() {
        let segments = ProgressSegmentsBar.Segment.knowledge(learned: 1, learning: 2, new: 3)
        XCTAssertEqual(segments.map(\.id), ["learned", "learning", "new"])
        XCTAssertEqual(segments.map(\.value), [1, 2, 3])
        XCTAssertEqual(segments.map(\.color), [Color.appMastery, .appLearning, .appRingTrack])
    }

    func testANegativeNewCountIsClampedToZero() {
        XCTAssertEqual(ProgressSegmentsBar.Segment.knowledge(learned: 1, learning: 0, new: -4).last?.value, 0)
    }

    func testASetSummaryUsesTotalMinusKnownMinusLearningAsNew() {
        let summary = CatalogSetSummary(set: CatalogSetKey(level: .a1, topic: .food), total: 6, met: 3, known: 1,
                                        learning: 2)
        XCTAssertEqual(summary.new, 3)
        XCTAssertEqual(summary.barSegments.map(\.value), [1, 2, 3])
    }
}
