import Foundation
import SwiftData

struct QuizQuestion {
    let wordID: PersistentIdentifier
    let prompt: String
    let promptSide: WordSide
    let correctAnswer: String
    let options: [String]

    static func generate(from words: [Word], count: Int) -> [QuizQuestion] {
        generate(questions: words.shuffled(), pool: words, count: count)
    }

    /// One question per word of `questions.prefix(count)`, in order, with distractors from `pool`.
    /// Needs a pool of at least four words.
    static func generate(questions: [Word], pool: [Word], count: Int) -> [QuizQuestion] {
        guard pool.count >= 4 else { return [] }
        return questions.prefix(count).compactMap { word in
            let promptSide: WordSide = Bool.random() ? .translation : .term
            let answerSide = promptSide.other
            let correct = word.text(on: answerSide)
            // Deduplicate by text: words with the same translation must not
            // produce two identical answer options.
            var seen: Set<String> = [correct]
            var distractors: [String] = []
            for candidate in pool.shuffled() where distractors.count < 3 {
                guard candidate.persistentModelID != word.persistentModelID else { continue }
                let text = candidate.text(on: answerSide)
                if seen.insert(text).inserted {
                    distractors.append(text)
                }
            }
            guard !distractors.isEmpty else { return nil }
            return QuizQuestion(
                wordID: word.persistentModelID,
                prompt: word.text(on: promptSide),
                promptSide: promptSide,
                correctAnswer: correct,
                options: ([correct] + distractors).shuffled()
            )
        }
    }
}
