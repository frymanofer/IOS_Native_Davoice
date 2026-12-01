import XCTest
@testable import CarAgent

// The car demo's models (Agent/ModelStore.swift): the same entries as the other car apps' model registry, and the one-time switch to a
// new default.
final class ModelTests: XCTestCase {
    private var defaults: UserDefaults!
    private let suite = "CarAgentTests.ModelTests"

    override func setUp() {
        UserDefaults().removePersistentDomain(forName: suite)
        defaults = UserDefaults(suiteName: suite)
    }

    override func tearDown() {
        UserDefaults().removePersistentDomain(forName: suite)
    }

    func testTheDefaultIsG12wAndG3cStaysListed() {
        XCTAssertEqual("davoice-automotive-agent-0.6b-g12w-it1", CarModel.defaultId)
        XCTAssertEqual([CarModel.g3c.id, CarModel.g12w.id], CarModel.all.map(\.id))
        XCTAssertEqual(CarModel.g12w.id, CarModel.selected(defaults).id)
    }

    func testANewDefaultReplacesTheEarlierPickOnce() {
        // an install from before the switch: g3c picked, no default recorded
        defaults.set(CarModel.g3c.id, forKey: "localLlmSelectedModel")
        XCTAssertEqual(CarModel.g12w.id, CarModel.selected(defaults).id)
        XCTAssertNil(defaults.string(forKey: "localLlmSelectedModel"))
        XCTAssertEqual(CarModel.g12w.id, defaults.string(forKey: "localLlmDefaultModel"))
        // a pick made after the switch stays
        defaults.set(CarModel.g3c.id, forKey: "localLlmSelectedModel")
        XCTAssertEqual(CarModel.g3c.id, CarModel.selected(defaults).id)
        // an unknown id falls back to the default
        defaults.set("removed-model", forKey: "localLlmSelectedModel")
        XCTAssertEqual(CarModel.g12w.id, CarModel.selected(defaults).id)
    }

    func testG12wHasG3csSettingsPlusItsOwn() {
        let a = CarModel.g3c, b = CarModel.g12w
        XCTAssertEqual(a.contextSize, b.contextSize)
        XCTAssertEqual(a.chatTemplate, b.chatTemplate)
        XCTAssertEqual(a.toolWording, b.toolWording)
        XCTAssertEqual(a.callGuards, b.callGuards)
        XCTAssertEqual(a.historyAsRun, b.historyAsRun)
        XCTAssertEqual(a.guidedToolCalls, b.guidedToolCalls)
        XCTAssertEqual(a.promptOrder, b.promptOrder)
        XCTAssertEqual(a.guardRetry, b.guardRetry)
        XCTAssertEqual(a.maxOperations, b.maxOperations)
        XCTAssertEqual(a.historyTurns, b.historyTurns)
        XCTAssertEqual(a.compactToolResults, b.compactToolResults)
        XCTAssertEqual(a.undo, b.undo)
        // g3c: none of g12w's own settings (the core's defaults are sent for it)
        XCTAssertEqual([], a.carToolsExtra)
        XCTAssertFalse(a.featuresTool)
        XCTAssertNil(a.replyReserve)
        XCTAssertNil(a.scope["domainWords"])
        XCTAssertEqual(["set_trunk", "set_steering_wheel_heater"], b.carToolsExtra)
        XCTAssertTrue(b.featuresTool)
        XCTAssertEqual(768, b.replyReserve)
        XCTAssertEqual(["en", "pt-BR"], b.prebuiltStates.keys.sorted())
    }

    func testTheScopeWordsReachTheCoreAsTheOtherAppsSendThem() {
        // the JSON the other apps send (CAR_TRUNK_DOMAIN_WORDS: one backslash in each regex)
        let want = #"{"enabled":true,"localMaxWords":10,"strictMaxWords":15,"hardMaxWords":22,"domainWords":["#
            + #""\\b(porta[ -]?malas?|portamalas?|bagageiro|frunk|trunk|tailgate|liftgate|tampa (traseira|dianteira|da mala|do porta[ -]?malas?)|mala (do carro|da frente|dianteira|traseira|aberta|fechada))\\b","#
            + #""\\b(abr\\w*|fech\\w*|fex\\w*|destrav\\w*|trav\\w*|levant\\w*|abaix\\w*|solt\\w*|liber\\w*|desc\\w*) (a |minha |essa )?(mala|traseira)\\b","#
            + #""\\b(open|close|shut|pop|unlock|lock)( up)? (the |my )?(front )?(boot|hatch)\\b","#
            + #""\\bvolante (quent\\w*|aquecid\\w*|gelad\\w*|fri[oa])\\b"]}"#
        XCTAssertEqual(want, Json.stringify(.obj(CarModel.g12w.scope)))
        XCTAssertEqual(#"{"enabled":true,"localMaxWords":10,"strictMaxWords":15,"hardMaxWords":22}"#, Json.stringify(.obj(CarModel.g3c.scope)))
    }
}
