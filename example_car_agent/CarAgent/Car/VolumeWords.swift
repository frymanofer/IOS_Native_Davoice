import Foundation

// Which way the driver wants the volume, from their own words (2026-12-09 phone: "The volume is too high..." -> the model called
// set_volume {action: "up"}, twice, 15 -> 18). set_volume corrects an "up" / "down" that contradicts a clear complaint or request.
// Only clear phrases count; a sentence with words for both ways (or none) leaves the model's choice alone. Same rules as the React
// Native car app (src/car/volumeWords.ts, shared fixture volume_direction.json).
enum VolumeWords {
    /// lower case, no accents, single spaces
    private static func fold(_ s: String) -> String {
        let t = re("[\\u0300-\\u036f]").replace(s.lowercased().decomposedStringWithCanonicalMapping, with: "")
        return re("\\s+").replace(re("[’']").replace(t, with: "'"), with: " ")
    }

    private static let sound = "(?:(?:the|o|a|esse|essa|this|that) )?(?:volume|sound|music|radio|it|this|that|som|musica)"
    private static let down = [
        "too (?:loud|high)",
        "(?:so|very|really|way) loud",
        "(?:hurts?|hurting) my ears",
        "quieter",
        "softer",
        "(?:turn|bring|put) \(sound) down",
        "(?:turn|bring) down \(sound)",
        "(?:lower|reduce|decrease) \(sound)",
        "volume down",
        "(?:muito|bem|tao) alt[oa]",
        "alt[oa] demais",
        "(?:abaixa|abaixe|abaixar|diminui|diminua|diminuir|reduz|reduza)",
        "(?:baixa|baixe) \(sound)",
        "mais baix[oa]",
        "estourando",
    ]
    private static let up = [
        "too (?:low|quiet|soft)",
        "(?:can't|cannot|can not|don't|do not) hear",
        "(?:barely|hardly) hear",
        "louder",
        "(?:turn|crank|pump|bring) \(sound) up",
        "(?:turn|crank|pump) up \(sound)",
        "(?:raise|increase|boost) \(sound)",
        "volume up",
        "(?:muito|bem|tao) baix[oa]",
        "baix[oa] demais",
        "(?:aumenta|aumente|aumentar|sobe|suba|subir)",
        "mais alt[oa]",
        "nao (?:to|estou|consigo|da pra|da para) ouvi(?:ndo|r)",
    ]
    private static func any(_ parts: [String]) -> String { "(?<![a-z])(?:\(parts.joined(separator: "|")))(?![a-z])" }
    private static let downPattern = any(down)
    private static let upPattern = any(up)

    /// "up" / "down" when the words ask clearly for one way, else nil.
    static func volumeDirection(_ userText: String) -> String? {
        let t = fold(userText)
        let d = re(downPattern).has(t), u = re(upPattern).has(t)
        return d == u ? nil : d ? "down" : "up"
    }
}
