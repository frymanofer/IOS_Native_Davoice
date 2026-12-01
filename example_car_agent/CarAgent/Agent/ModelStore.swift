import Foundation
import os

// The car agent's models (as the other example_car_agent apps' model registry): the DaVoice Automotive Agent 0.6B (Qwen3-0.6B fine-tuned
// for the car, q4_0, 382 MB), downloaded on first use, sha256-checked; and its pre-warmed KV states (the system prompt already processed,
// per language), so the first start does not spend ~40 s processing the prompt on the phone. The app has no model picker: it runs the
// car demo's default (CarModel.defaultId).

struct PrebuiltState {
    let url: String
    let sha256: String
    let sizeBytes: Int64
}

/// One model and the agent settings it was trained / evaluated with (the same as the other apps' model registry entry).
struct CarModelConfig {
    let id: String
    let displayName: String
    let fileName: String
    let url: String
    let sizeBytes: Int64
    let sha256: String
    let contextSize: Int
    let chatTemplate: JObj
    let toolWording: String
    /// Car tools this model sees on top of the vw_demo profile, in the catalog's order (2026-11-30: g12w was trained with the 24-tool
    /// list = vw_demo + set_trunk + set_steering_wheel_heater). Empty = the profile only (g3c's 22).
    var carToolsExtra: [String] = []
    /// Agent configure "featuresTool" (core round 23): the model gets describe_features and answers "what can you do?" itself. Only for a
    /// model trained with it (g12w); it changes the prompt. Sent every time (shared agent).
    var featuresTool = false
    let callGuards: String
    let historyAsRun: Bool
    let guidedToolCalls: Bool
    let promptOrder: String
    let guardRetry: Bool
    let maxOperations: Int
    let historyTurns: Int
    let compactToolResults: Bool
    /// Agent configure "replyReserve" (core r23c): tokens kept free for the reply when the history is fitted into the context. nil = the
    /// core's 1536. g12w pt-BR on the S20: 1536 left 4608 of 6144 for the prompt and the history was cut to 2 turns.
    var replyReserve: Int?
    let scope: JObj
    let undo: Bool
    let prebuiltStates: [String: PrebuiltState]
}

enum CarModel {
    private static let r2 = "https://pub-27f94b1602c647ab95a601086cf52820.r2.dev/agent-llm"

    /// Qwen3's chat format, thinking off.
    static let qwen3Template: JObj = [
        "systemPrefix": "<|im_start|>system\n",
        "userPrefix": "<|im_start|>user\n",
        "assistantPrefix": "<|im_start|>assistant\n",
        "turnSuffix": "<|im_end|>\n",
        "systemMode": "role",
        "stopSequences": ["<|im_end|>"],
        "generationPrefix": "<think>\n\n</think>\n\n",
        "spacedToolJson": true,
    ]

    /// The command scope of every round-20+ evaluation (localMaxWords 10, strictMaxWords 15, hardMaxWords 22).
    static let scope: JObj = ["enabled": true, "localMaxWords": 10, "strictMaxWords": 15, "hardMaxWords": 22]

    /// The command scope's extra car words for the trunk and the steering wheel heater (as the other apps' CAR_TRUNK_DOMAIN_WORDS; core
    /// std::regex, ECMAScript + icase).
    static let trunkDomainWords = [
        #"\b(porta[ -]?malas?|portamalas?|bagageiro|frunk|trunk|tailgate|liftgate|tampa (traseira|dianteira|da mala|do porta[ -]?malas?)|mala (do carro|da frente|dianteira|traseira|aberta|fechada))\b"#,
        #"\b(abr\w*|fech\w*|fex\w*|destrav\w*|trav\w*|levant\w*|abaix\w*|solt\w*|liber\w*|desc\w*) (a |minha |essa )?(mala|traseira)\b"#,
        #"\b(open|close|shut|pop|unlock|lock)( up)? (the |my )?(front )?(boot|hatch)\b"#,
        #"\bvolante (quent\w*|aquecid\w*|gelad\w*|fri[oa])\b"#,
    ]

    /// Automotive Agent g3c_it3639: the car demo's default from 2026-11-17 to 2026-12-01 (kept listed for a rollback).
    static let g3c = CarModelConfig(
        id: "davoice-automotive-agent-0.6b-g3c-it3639",
        displayName: "DaVoice Automotive Agent 0.6B",
        fileName: "davoice-automotive-qwen3-0.6b-g3c-it3639-q4_0.gguf",
        url: "\(r2)/auto16_g3c_it3639-q4_0.gguf",
        sizeBytes: 381_565_920,
        sha256: "c39fbd65b259573d67dfb7da1935f1d0087156d7eefd97e131536a436c4d0ba8",
        // Same decisions as 8192 on the phone, 0.23 GB less.
        contextSize: 6144,
        chatTemplate: qwen3Template,
        toolWording: "h3d",
        callGuards: "correct",
        historyAsRun: true,
        guidedToolCalls: true,
        promptOrder: "cache",
        guardRetry: true,
        maxOperations: 2,
        historyTurns: 6,
        compactToolResults: true,
        scope: scope,
        undo: true,
        prebuiltStates: [
            "en": PrebuiltState(url: "\(r2)/prewarm/g3c_it3639_prewarm_en.kvstate",
                                sha256: "75a35e15c774b9b63223b4b71e3283f6abffbf3b52e6343f16b04d9f26cd325f", sizeBytes: 426_699_589),
            "pt-BR": PrebuiltState(url: "\(r2)/prewarm/g3c_it3639_prewarm_pt-BR.kvstate",
                                   sha256: "f794a202844afdcb754678ce092da729dbdc66377c5e39c78d81300c683f11a0", sizeBytes: 429_681_893),
        ])

    /// Automotive Agent g12w_it1 (round 23): the car demo's default since 2026-12-01 (as the other apps). g12w_it1 = 0.7 * g10 + 0.3 * g11
    /// (exact LoRA merge). Same settings as g3c plus the 24-tool list, the trunk scope words it was evaluated with, describe_features and a
    /// 768-token reply reserve. Needs the round-23 core. Its pre-warmed states were made by the React Native app: they fit only while this
    /// app builds the same prompt (packs, tools, configure).
    static let g12w = CarModelConfig(
        id: "davoice-automotive-agent-0.6b-g12w-it1",
        displayName: "DaVoice Automotive Agent 0.6B (g12w)",
        fileName: "davoice-automotive-qwen3-0.6b-g12w-it1-q4_0.gguf",
        url: "\(r2)/auto23_g12w_it1-q4_0.gguf",
        sizeBytes: 381_565_920,
        sha256: "c120a24042d1255f7189e3a1b1e6b2beb72de3e675a22182145e8ad553e4dfea",
        contextSize: 6144,
        chatTemplate: qwen3Template,
        toolWording: "h3d",
        carToolsExtra: ["set_trunk", "set_steering_wheel_heater"],
        featuresTool: true,
        callGuards: "correct",
        historyAsRun: true,
        guidedToolCalls: true,
        promptOrder: "cache",
        guardRetry: true,
        maxOperations: 2,
        historyTurns: 6,
        compactToolResults: true,
        // core r23c: 768 tokens for the reply (a tool call or a short sentence) instead of 1536, so the 6-turn history fits in 6144
        replyReserve: 768,
        // the scope of every round-20+ evaluation + the trunk / steering wheel words
        scope: scope + ["domainWords": JSON(trunkDomainWords)],
        undo: true,
        prebuiltStates: [
            "en": PrebuiltState(url: "\(r2)/prewarm/g12w_it1_prewarm_en.kvstate",
                                sha256: "db086b7906a7bad2cd91c3fa89033066bac7845aaf23d9e7a03c7c9a37af0969", sizeBytes: 457_440_261),
            "pt-BR": PrebuiltState(url: "\(r2)/prewarm/g12w_it1_prewarm_pt-BR.kvstate",
                                   sha256: "c538d5a768695e3ec503c0aaefeb0f86e63458dbd041070410b49de486746df8", sizeBytes: 460_422_565),
        ])

    static let all = [g3c, g12w]

    /// The car demo's model: g12w_it1 since 2026-12-01 (was g3c_it3639). Changing it switches every install to the new default once
    /// (selected). Rollback = g3c.id.
    static let defaultId = g12w.id
    /// The default before the app recorded it (installs from before 2026-12-01 ran g3c).
    private static let earlierDefaultId = g3c.id
    private static let defaultKey = "localLlmDefaultModel"
    private static let selectedKey = "localLlmSelectedModel"

    /// The model to run: the demo's earlier pick, unless the default changed since (then the new default, once: the earlier pick is
    /// cleared, as the other apps' model registry); an unknown id falls back to the default.
    static func selected(_ defaults: UserDefaults = .standard) -> CarModelConfig {
        if (defaults.string(forKey: defaultKey) ?? earlierDefaultId) != defaultId {
            defaults.set(defaultId, forKey: defaultKey)
            defaults.removeObject(forKey: selectedKey)
        }
        let id = defaults.string(forKey: selectedKey) ?? defaultId
        return all.first { $0.id == id } ?? all.first { $0.id == defaultId }!
    }
}

final class ModelStore {
    let dir: URL
    let model: CarModelConfig
    private let log = Logger(subsystem: "io.davoice.caragent", category: "LocalLLM")

    /// The newest saved states kept (each is ~430 MB).
    static let kvStatesKept = 2

    init(_ model: CarModelConfig) {
        self.model = model
        dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("local_llm/models")
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        // ~800 MB of model and state: not for iCloud backups
        var d = dir
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try? d.setResourceValues(values)
    }

    var modelFile: URL { dir.appendingPathComponent(model.fileName) }
    func isDownloaded() -> Bool { FileManager.default.fileExists(atPath: modelFile.path) }

    private var kvPrefix: String { "\(model.fileName).\(model.sha256.prefix(12)).ctx\(model.contextSize)." }

    /// A saved KV state for the prompt's system part (promptKey, see stablePromptKey).
    func kvStatePath(_ promptKey: String) -> String { dir.appendingPathComponent("\(kvPrefix)\(promptKey).kvstate").path }
    private func prebuiltStatePath(_ language: String) -> URL { dir.appendingPathComponent("\(kvPrefix)prebuilt-\(language).kvstate") }

    /// Downloads the model (sha256 checked; a temporary file renamed when complete).
    func download(_ onProgress: @escaping (Double) -> Void) async throws {
        if isDownloaded() { return }
        let bytes = model.sizeBytes
        try await Downloader.fetch(URL(string: model.url)!, to: modelFile, sha256: model.sha256, expectedBytes: bytes) {
            onProgress(Double($0) / Double(bytes))
        }
    }

    /// The pre-warmed state of language, downloaded if there is one and the phone has not saved its own; nil when none. A failure only
    /// logs: the phone then warms up itself.
    func downloadPrebuiltState(_ language: String, _ onProgress: @escaping (Double) -> Void) async -> String? {
        guard let entry = model.prebuiltStates[language] else { return nil }
        let dest = prebuiltStatePath(language)
        if FileManager.default.fileExists(atPath: dest.path) { return dest.path }
        // the phone already saved its own state for this language (states are named "<language>-<prompt hash>")
        let names = (try? FileManager.default.contentsOfDirectory(atPath: dir.path)) ?? []
        if names.contains(where: { $0.hasPrefix("\(kvPrefix)\(language)-") && $0.hasSuffix(".kvstate") }) { return nil }
        do {
            try await Downloader.fetch(URL(string: entry.url)!, to: dest, sha256: entry.sha256, expectedBytes: entry.sizeBytes) {
                onProgress(Double($0) / Double(entry.sizeBytes))
            }
            return dest.path
        } catch {
            log.warning("pre-warmed state not downloaded (the phone warms up itself): \(error.localizedDescription, privacy: .public)")
            return nil
        }
    }

    /// Saved states: the newest kvStatesKept are kept, the others deleted.
    func deleteOldStates() {
        let fm = FileManager.default
        let urls = ((try? fm.contentsOfDirectory(at: dir, includingPropertiesForKeys: [.contentModificationDateKey])) ?? [])
            .filter { $0.lastPathComponent.hasSuffix(".kvstate") || $0.lastPathComponent.hasSuffix(".kvstate.tmp") }
        func date(_ u: URL) -> Date { (try? u.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast }
        var kept = 0
        for u in urls.sorted(by: { date($0) > date($1) }) {
            let n = u.lastPathComponent
            if n.hasPrefix(kvPrefix) && !n.hasSuffix(".tmp") && kept < Self.kvStatesKept {
                kept += 1
                continue
            }
            try? fm.removeItem(at: u)
        }
    }
}

/// Which saved state fits this prompt: a hash of its system part WITHOUT the date line (which changes every day). FNV-1a, 32 bits over
/// UTF-16 code units, the same value as the other apps' stablePromptKey.
func stablePromptKey(_ prompt: String, _ dateText: String) -> String {
    let system = prompt.range(of: "<|im_start|>user").map { String(prompt[..<$0.lowerBound]) } ?? prompt
    let withoutDate = system.components(separatedBy: dateText).joined()
    var h: UInt32 = 0x811c_9dc5
    for unit in withoutDate.utf16 {
        h ^= UInt32(unit)
        h = h &* 0x0100_0193
    }
    let hex = String(h, radix: 16)
    return String(repeating: "0", count: max(0, 8 - hex.count)) + hex
}
