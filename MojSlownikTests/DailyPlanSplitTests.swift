import XCTest
@testable import MojSlownik

/// The 50/50 share of the planned new words between catalog entries and own never-reviewed words.
final class DailyPlanSplitTests: XCTestCase {
    private func split(planned: Int, goal: Int, introduced: Int = 0, catalog: Int = 100,
                       own: Int = 100) -> DailyPlan.NewWordQuota {
        DailyPlan.splitNewWords(planned: planned, goal: goal, introducedCatalog: introduced,
                                catalogAvailable: catalog, ownAvailable: own)
    }

    func testEvenGoalSplitsInHalf() {
        XCTAssertEqual(split(planned: 10, goal: 10), .init(own: 5, catalog: 5))
    }

    func testOddGoalGivesTheOddSlotToOwnWords() {
        XCTAssertEqual(split(planned: 5, goal: 5), .init(own: 3, catalog: 2))
    }

    func testGoalOneIsOwnFirstAndFallsBackToTheCatalog() {
        XCTAssertEqual(split(planned: 1, goal: 1), .init(own: 1, catalog: 0))
        XCTAssertEqual(split(planned: 1, goal: 1, own: 0), .init(own: 0, catalog: 1))
    }

    func testShortOwnSideGivesItsSlotsToTheCatalog() {
        XCTAssertEqual(split(planned: 5, goal: 5, own: 1), .init(own: 1, catalog: 4))
    }

    func testShortCatalogGivesItsSlotsToOwnWords() {
        XCTAssertEqual(split(planned: 5, goal: 5, catalog: 1), .init(own: 4, catalog: 1))
    }

    func testNoCatalogMeansOwnWordsTakeEverySlot() {
        XCTAssertEqual(split(planned: 5, goal: 5, catalog: 0), .init(own: 5, catalog: 0))
        XCTAssertEqual(split(planned: 5, goal: 5, catalog: 0, own: 2), .init(own: 2, catalog: 0))
    }

    func testBothSidesShort() {
        XCTAssertEqual(split(planned: 5, goal: 5, catalog: 1, own: 1), .init(own: 1, catalog: 1))
        XCTAssertEqual(split(planned: 5, goal: 5, catalog: 0, own: 0), .zero)
    }

    func testNothingIsPlannedUnderTheBacklogRuleOrWhenTheGoalIsReached() {
        XCTAssertEqual(split(planned: 0, goal: 5), .zero)
        XCTAssertEqual(split(planned: -3, goal: 5), .zero)
    }

    func testNegativeInputsAreClampedToZero() {
        XCTAssertEqual(split(planned: 5, goal: -4, introduced: -2, catalog: -1, own: 100), .init(own: 5, catalog: 0))
        XCTAssertEqual(split(planned: 5, goal: 5, catalog: 100, own: -7), .init(own: 0, catalog: 5))
    }

    func testCatalogWordsIntroducedTodayUseUpTheCatalogHalf() {
        // Goal 5, 2 catalog words introduced, 3 planned: the catalog half is used up.
        XCTAssertEqual(split(planned: 3, goal: 5, introduced: 2), .init(own: 3, catalog: 0))
        // Goal 10, 6 introduced (over the half), 4 planned.
        XCTAssertEqual(split(planned: 4, goal: 10, introduced: 6), .init(own: 4, catalog: 0))
        XCTAssertEqual(split(planned: 4, goal: 10, introduced: 6, own: 1), .init(own: 1, catalog: 3),
                       "a short own side still gives its slots to the catalog")
        // Goal 10, 1 introduced, 9 planned: 4 + 5.
        XCTAssertEqual(split(planned: 9, goal: 10, introduced: 1), .init(own: 5, catalog: 4))
    }

    func testTheSplitStaysWithinPlannedAndAvailabilityOverASmallGrid() {
        for goal in [1, 2, 5, 10] {
            for introduced in 0...goal {
                for planned in 0...(goal - introduced) {
                    for catalog in 0...6 {
                        for own in 0...6 {
                            let quota = split(planned: planned, goal: goal, introduced: introduced,
                                              catalog: catalog, own: own)
                            let context = "goal \(goal) introduced \(introduced) planned \(planned) c\(catalog) o\(own)"
                            XCTAssertLessThanOrEqual(quota.total, planned, context)
                            XCTAssertLessThanOrEqual(quota.catalog, catalog, context)
                            XCTAssertLessThanOrEqual(quota.own, own, context)
                            XCTAssertEqual(quota.total, min(planned, catalog + own), context)
                        }
                    }
                }
            }
        }
    }
}
