import SwiftUI

/// Card word that never breaks mid-word: the first scale at which the longest word fits on one
/// line wins, so phrases still wrap between words. Keep it out of lists (up to five candidates).
struct WholeWordText: View {
    let text: String
    let baseSize: CGFloat
    var color: Color = .appInk

    private static let scales: [CGFloat] = [1.0, 0.85, 0.7, 0.55, 0.4]

    private var words: [String] { text.components(separatedBy: .whitespacesAndNewlines).filter { !$0.isEmpty } }

    /// The widest word at the base size (measured with the same font weight, not by character count).
    private var longestWord: String {
        let font = UIFont.systemFont(ofSize: baseSize, weight: .heavy)
        func width(_ word: String) -> CGFloat { (word as NSString).size(withAttributes: [.font: font]).width }
        return words.max { width($0) < width($1) } ?? text
    }

    var body: some View {
        let longest = longestWord
        ViewThatFits(in: .horizontal) {
            ForEach(Self.scales.dropLast(), id: \.self) { scale in
                VStack(spacing: 0) {
                    // Sets the ideal width to the longest word, so a candidate only fits when no word breaks.
                    Text(longest)
                        .font(.system(size: baseSize * scale, weight: .heavy))
                        .fixedSize()
                        .frame(height: 0)
                        .hidden()
                        .accessibilityHidden(true)
                    Text(text)
                        .font(.system(size: baseSize * scale, weight: .heavy))
                        .multilineTextAlignment(.center)
                        .foregroundStyle(color)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(minWidth: 0, idealWidth: 0, maxWidth: .infinity)
                }
            }
            // Last resort: no hidden sizing text, so the card width wins and every word may shrink.
            Text(text)
                .font(.system(size: baseSize * (Self.scales.last ?? 0.4), weight: .heavy))
                .multilineTextAlignment(.center)
                .foregroundStyle(color)
                .lineLimit(max(1, words.count))
                .minimumScaleFactor(0.3)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity)
        }
    }
}
