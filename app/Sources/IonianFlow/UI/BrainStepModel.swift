import Foundation

/// What the step "Your brain" of the setup guide needs to know. The model reads no file: `isBrain` is the only way it asks about one.
struct BrainStepInput {
    var home: URL
    var foundBrain: URL?
    var knownVaults: [VaultSweeper.Vault]
    var connected: URL?
    var selected: URL?
    var picked: URL?
    var pendingPick: URL?
    var unreadable: Bool
    var expanded: Bool
    var isBrain: (URL) -> Bool
}

enum PrimaryAction: Equatable {
    case connect(URL)
    case next
}

struct BrainStepModel {
    struct Row: Equatable {
        let url: URL
        let title: String
        let detail: String
        let badge: String?
        let selected: Bool
    }

    /// A text link under the rows. The view acts on the case, never on the title.
    enum Link: Hashable {
        case useAnotherFolder
        case chooseFolder
        case chooseYourBrain
        case getBrain

        var title: String {
            switch self {
            case .useAnotherFolder: return "Use another folder ›"
            case .chooseFolder: return "Choose a folder ›"
            case .chooseYourBrain: return "Choose your brain ›"
            case .getBrain: return AwareApp.getBrainTitle
            }
        }

        /// The page a link opens in the browser, for the links that open one.
        var url: URL? { self == .getBrain ? AwareApp.getBrainURL : nil }
    }

    /// A button inside a notice. The view acts on the case.
    enum NoticeButton: Hashable {
        case useAsNotesFolder
        case pickAgain

        var title: String { self == .useAsNotesFolder ? "Use as notes folder" : "Pick again" }
    }

    struct Notice: Equatable {
        let text: String
        var buttons: [NoticeButton] = []
    }

    var rows: [Row] = []
    /// Whether the other folders show. The view keeps it once true, so choosing the brain row does not fold the list away.
    var isExpanded = false
    var lead = ""
    var lines: [String] = []
    var links: [Link] = []
    var primaryTitle = ""
    var primaryAction = PrimaryAction.next
    var showsSkip = false
    var notice: Notice?

    static let foundLead = "Your Ionian Brain was found. Ionian Flow learns the names and terms in your notes. "
        + "The notes are only read. Nothing leaves your Mac."
    static let noBrainLead = "Optional. An Ionian Brain is a folder of notes that you and your AI agents share. "
        + "Connect yours and Ionian Flow learns your words. The notes are only read. Nothing leaves your Mac."
    static let generalLead = "Optional. Ionian Flow learns the names and terms in your notes. The notes are only read. Nothing leaves your Mac."
    static let awareLine = "Aware can propose to-dos from your meetings. You switch it on later, on its own page."
    static let plainLine = "Words are learned from this folder. Aware needs an Ionian Brain."
    static let notBrainText = "This folder does not look like an Ionian Brain."
    static let unreadableText = "Ionian Flow cannot read this folder."

    private static func same(_ a: URL?, _ b: URL?) -> Bool {
        guard let a, let b else { return false }
        return a.resolvingSymlinksInPath().path == b.resolvingSymlinksInPath().path
    }

    static func make(_ input: BrainStepInput) -> BrainStepModel {
        let effective = input.selected ?? input.connected ?? input.foundBrain
        let expanded = input.expanded || (effective != nil && !same(effective, input.foundBrain))

        func detail(_ url: URL) -> String {
            let path = url.path, home = input.home.path
            return path == home ? "~" : path.hasPrefix(home + "/") ? "~" + path.dropFirst(home.count) : path
        }
        func row(_ url: URL, title: String? = nil, badge: String? = nil) -> Row {
            Row(url: url, title: title ?? url.lastPathComponent, detail: detail(url), badge: badge, selected: same(url, effective))
        }

        var rows: [Row] = []
        func shown(_ url: URL) -> Bool { rows.contains { same($0.url, url) } }
        if let brain = input.foundBrain { rows.append(row(brain, badge: "Recommended")) }
        let vaultURLs = expanded ? input.knownVaults.map(\.url) : []
        for url in [input.connected, input.picked].compactMap({ $0 }) where !shown(url) && !vaultURLs.contains(where: { same($0, url) }) {
            rows.append(row(url))
        }
        for vault in input.knownVaults where expanded && !shown(vault.url) { rows.append(row(vault.url, title: vault.name)) }

        var model = BrainStepModel()
        model.rows = rows
        model.isExpanded = expanded
        model.lead = input.connected != nil ? generalLead : input.foundBrain != nil ? foundLead : effective == nil ? noBrainLead : generalLead
        let noBrainRow = !rows.contains { input.isBrain($0.url) }
        model.links = (noBrainRow ? [.chooseYourBrain, .getBrain] : []) + [expanded ? .chooseFolder : .useAnotherFolder]

        if input.pendingPick != nil {
            model.notice = Notice(text: notBrainText, buttons: [.useAsNotesFolder, .pickAgain])
        } else if input.unreadable {
            model.notice = Notice(text: unreadableText)
        } else if let effective {
            if same(effective, input.connected), let connected = input.connected {
                model.lines.append("Connected to \(VaultSweeper.name(of: connected)). The first scan runs in the background and can take a few minutes.")
            }
            model.lines.append(input.isBrain(effective) ? awareLine : plainLine)
        }

        if let effective {
            let isConnected = same(effective, input.connected)
            model.primaryTitle = isConnected ? "Continue" : "Connect"
            model.primaryAction = isConnected ? .next : .connect(effective)
        } else {
            model.primaryTitle = "Skip"
        }
        model.showsSkip = model.primaryTitle == "Connect"
        return model
    }

    static func perform(_ action: PrimaryAction, isReadable: (URL) -> Bool, connectVault: (URL) -> Void, goNext: () -> Void) -> Bool {
        if case .connect(let url) = action {
            guard isReadable(url) else { return false }
            connectVault(url)
        }
        goNext()
        return true
    }
}

/// What the system folder picker says when the guide opens it.
struct PickerTexts: Equatable {
    let title: String
    let message: String
    let prompt: String

    static let brain = PickerTexts(title: "Choose your brain", message: "Pick the folder of your Ionian Brain. Ionian Flow only reads it.", prompt: "Choose")
    static let notes = PickerTexts(title: "Choose a folder", message: "Pick a folder of Markdown notes. Ionian Flow only reads it.", prompt: "Choose")
}
