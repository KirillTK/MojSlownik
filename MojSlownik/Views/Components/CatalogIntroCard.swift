import SwiftUI

/// The open "new word" card of the Today session: the catalog entry with its translation, part of
/// speech and example, and two actions, "Learn" (the only accent button) and "I already know this".
/// It is not a button and does not flip.
struct CatalogIntroCard: View {
    let entry: CatalogEntry
    let pair: LanguagePair
    let learn: () -> Void
    let known: () -> Void

    @ScaledMetric(relativeTo: .largeTitle) private var cardWordSize: CGFloat = 38

    private var header: String { "\(String(localized: "New word")), \(entry.set.displayName)" }

    private var accessibilityLabelText: String {
        String(localized: "\(header): \(entry.term) — \(entry.gloss), \(entry.partOfSpeech.title)")
    }

    private var accessibilityValueText: String {
        [entry.example, entry.exampleTranslation].compactMap { $0 }.joined(separator: ". ")
    }

    var body: some View {
        VStack(spacing: AppSpacing.xl) {
            card
            VStack(spacing: AppSpacing.xs) {
                Button("Learn", action: learn)
                    .buttonStyle(PrimaryButtonStyle(kind: .accent))
                    .accessibilityIdentifier("catalogLearnButton")
                Button(action: known) {
                    Text("I already know this")
                        .font(.body.weight(.semibold))
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .foregroundStyle(Color.appAccentText)
                .accessibilityIdentifier("catalogKnownButton")
            }
        }
    }

    private var card: some View {
        let shape = RoundedRectangle(cornerRadius: AppRadius.flashcard, style: .continuous)
        return content
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(accessibilityLabelText)
            .accessibilityValue(accessibilityValueText)
            .accessibilityIdentifier("catalogIntroCard")
            .background(Color.cardBackground, in: shape)
            .overlay { shape.strokeBorder(Color.appCardEdge, lineWidth: 1) }
            .overlay(alignment: .topTrailing) {
                // A sibling of the card element, so speaking is its own control.
                PronounceButton(text: entry.term, language: pair.term)
                    .padding(AppSpacing.s)
            }
    }

    private var content: some View {
        VStack(spacing: AppSpacing.m) {
            pills
            VStack(spacing: AppSpacing.xs) {
                WholeWordText(text: entry.term, baseSize: cardWordSize)
                Text(entry.gloss)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(Color.appInk)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                Text(entry.partOfSpeech.title)
                    .font(.footnote)
                    .foregroundStyle(Color.subtleText)
            }
            .frame(maxWidth: .infinity)
            if let example = entry.example {
                VStack(alignment: .leading, spacing: AppSpacing.xs) {
                    Rectangle()
                        .fill(Color.appBorder)
                        .frame(height: 1)
                    Text(example)
                        .font(.body)
                        .foregroundStyle(Color.appInk)
                        .fixedSize(horizontal: false, vertical: true)
                    if let translation = entry.exampleTranslation {
                        Text(translation)
                            .font(.subheadline)
                            .foregroundStyle(Color.subtleText)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding(.top, AppSpacing.m)
        .padding(.horizontal, AppSpacing.l)
        .padding(.bottom, AppSpacing.l)
        .frame(maxWidth: .infinity, minHeight: 300, alignment: .top)
    }

    private var pills: some View {
        // One row when it fits, otherwise stacked.
        ViewThatFits(in: .horizontal) {
            HStackLayout(spacing: AppSpacing.xs) { pillItems }
            VStackLayout(alignment: .leading, spacing: AppSpacing.xs) { pillItems }
        }
        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
        .padding(.trailing, 56)
        .accessibilityHidden(true)
    }

    @ViewBuilder
    private var pillItems: some View {
        Label("New word", systemImage: "sparkles")
            .font(.caption.weight(.bold))
            .foregroundStyle(Color.appInk)
            .padding(.horizontal, AppSpacing.xs)
            .padding(.vertical, AppSpacing.xxs)
            .background(Color.appAccentSoft, in: Capsule())
            .fixedSize()
        Text(verbatim: entry.set.displayName)
            .font(.caption.weight(.bold))
            .foregroundStyle(Color.appInk)
            .padding(.horizontal, AppSpacing.xs)
            .padding(.vertical, AppSpacing.xxs)
            .background(Color.appSecondarySurface, in: Capsule())
            .fixedSize()
    }
}
