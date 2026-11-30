import XCTest
@testable import MojSlownik

final class FolderTrainingTests: XCTestCase {
    @MainActor
    func testQuizPromptsAndDistractorsStayInsideSelectedFolder() {
        let folderID = UUID()
        let pairs = [("вода", "woda"), ("хлеб", "chleb"), ("чай", "herbata"), ("кофе", "kawa")]
        let members = pairs.map { russian, polish in
            let word = Word(russian: russian, polish: polish, side: .term)
            return word
        }
        let outsider = Word(russian: "поезд", polish: "pociąg", side: .term)
        let index = MembershipIndex.linking(members, to: folderID)
        let scoped = FolderStore.words(members + [outsider], in: folderID, memberships: index)
        let questions = QuizQuestion.generate(from: scoped, count: 10)
        XCTAssertEqual(questions.count, 4)
        for question in questions {
            let sourceWord = members.first { $0.persistentModelID == question.wordID }
            XCTAssertNotNil(sourceWord)
            XCTAssertEqual(sourceWord?.text(on: question.promptSide), question.prompt)
            XCTAssertEqual(sourceWord?.text(on: question.promptSide.other), question.correctAnswer)
            XCTAssertTrue(members.map { $0.text(on: question.promptSide) }.contains(question.prompt))
            let allowedAnswers = Set(members.map { $0.text(on: question.promptSide.other) })
            XCTAssertTrue(Set(question.options).isSubset(of: allowedAnswers))
            XCTAssertTrue(question.options.contains(question.correctAnswer))
        }
        XCTAssertTrue(QuizQuestion.generate(from: FolderStore.words(members, in: UUID(), memberships: index), count: 10).isEmpty)
    }

    @MainActor
    func testGuidedQuizMakesOneQuestionPerWordInOrderWithDistractorsFromThePool() {
        let pairs = [("вода", "woda"), ("хлеб", "chleb"), ("чай", "herbata"), ("кофе", "kawa"), ("сыр", "ser")]
        let pool = pairs.map { Word(russian: $0.0, polish: $0.1, side: .term) }
        let asked = [pool[3], pool[0]]
        let questions = QuizQuestion.generate(questions: asked, pool: pool, count: 10)
        XCTAssertEqual(questions.map(\.wordID), asked.map(\.persistentModelID))
        for (question, word) in zip(questions, asked) {
            XCTAssertEqual(word.text(on: question.promptSide), question.prompt)
            XCTAssertEqual(word.text(on: question.promptSide.other), question.correctAnswer)
            XCTAssertEqual(question.options.count, 4)
            XCTAssertEqual(question.options.filter { $0 == question.correctAnswer }.count, 1)
            let allowed = Set(pool.map { $0.text(on: question.promptSide.other) })
            XCTAssertTrue(Set(question.options).isSubset(of: allowed))
        }
        XCTAssertEqual(QuizQuestion.generate(questions: asked, pool: pool, count: 1).count, 1)
    }

    @MainActor
    func testGuidedQuizNeedsAPoolOfFour() {
        let pool = [("вода", "woda"), ("хлеб", "chleb"), ("чай", "herbata")]
            .map { Word(russian: $0.0, polish: $0.1, side: .term) }
        XCTAssertTrue(QuizQuestion.generate(questions: pool, pool: pool, count: 10).isEmpty)
    }
}
