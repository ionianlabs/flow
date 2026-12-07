import Foundation

/// What the user has done at the step so far.
struct BrainStepState: Equatable {
    var selected: URL?
    var picked: URL?
    var pendingPick: URL?
    var expanded = false
    var unreadable = false
}

/// The step's live data and the user's moves in it. The guide window is built once; `windowShown` reloads the folders and starts the
/// step afresh each time the window comes up from closed.
final class BrainStepSession: ObservableObject {
    struct Context: Equatable {
        var foundBrain: URL?
        var knownVaults: [VaultSweeper.Vault]
        var connected: URL?
    }

    @Published private(set) var context: Context
    @Published var state: BrainStepState
    private let home: URL
    private let isBrain: (URL) -> Bool
    private let load: () -> Context

    init(home: URL, isBrain: @escaping (URL) -> Bool, state: BrainStepState = BrainStepState(), load: @escaping () -> Context) {
        self.home = home
        self.isBrain = isBrain
        self.load = load
        self.state = state
        context = load()
    }

    /// The running app's step: the real home folder, the real notes check and the real settings.
    static func live() -> BrainStepSession {
        let home = FileManager.default.homeDirectoryForCurrentUser
        return BrainStepSession(home: home, isBrain: BrainLines.isBrain) {
            Context(foundBrain: BrainLocator.find(vault: nil, environment: ProcessInfo.processInfo.environment, home: home, testDir: Settings.testDir),
                    knownVaults: VaultSweeper.knownVaults(), connected: Settings.vault)
        }
    }

    var model: BrainStepModel {
        BrainStepModel.make(BrainStepInput(
            home: home, foundBrain: context.foundBrain, knownVaults: context.knownVaults, connected: context.connected,
            selected: state.selected, picked: state.picked, pendingPick: state.pendingPick, unreadable: state.unreadable, expanded: state.expanded, isBrain: isBrain))
    }

    /// Choosing a row or a picked folder. A list that was open stays open, and a notice goes.
    func select(_ url: URL, picked: Bool = false) {
        state.expanded = model.isExpanded
        state.selected = url
        if picked { state.picked = url }
        state.unreadable = false
        state.pendingPick = nil
    }

    /// A folder from a picker. A pick for the brain that is not a brain waits for the user's choice.
    func pick(_ url: URL, mustBeBrain: Bool) {
        if mustBeBrain && !isBrain(url) {
            state.pendingPick = url
            state.unreadable = false
        } else {
            select(url, picked: true)
        }
    }

    func useAsNotesFolder() {
        guard let url = state.pendingPick else { return }
        select(url, picked: true)
    }

    func pickAgain() { state.pendingPick = nil }

    func showOthers() { state.expanded = true }

    func connectFailed() { state.unreadable = true }

    func clearNotice() {
        state.unreadable = false
        state.pendingPick = nil
    }

    func didConnect(_ url: URL) { context.connected = url }

    func windowShown(wasVisible: Bool) {
        guard !wasVisible else { return }
        context = load()
        state = BrainStepState()
    }
}
