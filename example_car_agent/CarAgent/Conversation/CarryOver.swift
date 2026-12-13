import Foundation
import os

// The recognizer's text that was already sent, carried into the next request (2026-12-09 S20): a request sent on the end-of-speech
// silence leaves Android's recognition session open, so after the reply the microphone's first results start with the OLD sentence
// ("Data voice hit the driver's seat to low Te." 3 s after "Could you say it again?" -> sent again as a new request; the next request
// came as "...seat to low. Hey, Dar Voice heat the driver's seat to medium?"). The recognizer may revise the old last word
// ("The?" -> "Te."). What was sent is cut off the front of the new text; nothing left = nothing new was said. iOS sends the whole
// text each time, so this rarely cuts anything here; kept for the same behaviour in all the car apps.
// Same rules as the React Native car app (src/conversation/carryOver.ts, shared fixture carry_over.json).
enum CarryOver {
    private static let accents: [Character: Character] = ["á": "a", "à": "a", "â": "a", "ã": "a", "é": "e", "ê": "e", "í": "i", "ó": "o",
                                                          "ô": "o", "õ": "o", "ú": "u", "ü": "u", "ç": "c"]
    private static func norm(_ w: String) -> String {
        let mapped = String(w.precomposedStringWithCanonicalMapping.lowercased().map { accents[$0] ?? $0 })
        return re("[^a-z0-9]").replace(mapped, with: "")
    }

    private static func distance(_ a: [Character], _ b: [Character]) -> Int {
        var d = Array(0...b.count)
        if a.isEmpty { return b.count }
        for i in 1...a.count {
            var prev = d[0]
            d[0] = i
            if b.isEmpty { continue }
            for j in 1...b.count {
                let keep = d[j]
                d[j] = min(d[j] + 1, d[j - 1] + 1, prev + (a[i - 1] == b[j - 1] ? 0 : 1))
                prev = keep
            }
        }
        return d[b.count]
    }
    /// The recognizer's revision of the same word ("The" -> "Te"), not a new word.
    private static func revised(_ a: String, _ b: String) -> Bool {
        a == b || distance(Array(a), Array(b)) <= max(1, max(a.count, b.count) / 3)
    }

    private static func split(_ s: String) -> [String] { re("\\s+").split(s.trimmed).filter { !$0.isEmpty } }

    /// text without the already-sent sent at its front; nil = it does not start with it (a new recognition session).
    static func cutCarriedOver(_ text: String, _ sent: String) -> String? {
        let said = split(text)
        let old = split(sent).map(norm).filter { !$0.isEmpty }
        if old.count < 2 { return nil }
        let words = said.map(norm)
        var k = 0
        while k < old.count && k < words.count && words[k] == old[k] { k += 1 }
        if k < old.count - 1 { return nil }
        var rest = Array(said.dropFirst(k))
        // the last old word revised ("The?" -> "Te.")
        if k == old.count - 1 && !rest.isEmpty && revised(norm(rest[0]), old[k]) { rest = Array(rest.dropFirst()) }
        return rest.joined(separator: " ")
    }

    // what was sent last (one recognizer at a time)
    private static var sentText = ""
    private static let logger = Logger(subsystem: "io.davoice.caragent", category: "STT")

    /// The recognizer's text just went out as a request.
    static func noteSentSpeech(_ text: String) { sentText = text.trimmed }

    /// A new recognizer result without what was already sent ("" = nothing new yet).
    static func withoutCarriedOver(_ text: String) -> String {
        if sentText.isEmpty || text.isEmpty { return text }
        guard let cut = cutCarriedOver(text, sentText) else {
            sentText = "" // a new session: its text is all new
            return text
        }
        if cut != text.trimmed { logger.info("[STT] carried over from the last request, cut: \"\(text, privacy: .public)\" -> \"\(cut, privacy: .public)\"") }
        return cut
    }
}
