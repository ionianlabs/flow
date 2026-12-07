import Foundation
import Testing
@testable import IonianFlow

extension IonianFlowTests {
@Suite struct BrainStepModelChecks {
    static let home = URL(fileURLWithPath: "/Users/tester", isDirectory: true)
    static let brain = home.appendingPathComponent("Ionian/brain", isDirectory: true)
    static let notes = home.appendingPathComponent("Vaults/Notes", isDirectory: true)
    static let journal = home.appendingPathComponent("Vaults/Journal", isDirectory: true)
    static let work = home.appendingPathComponent("Notes/work", isDirectory: true)
    static let ideas = home.appendingPathComponent("Notes/ideas", isDirectory: true)
    static let vaults = [VaultSweeper.Vault(name: "Notes", url: notes), VaultSweeper.Vault(name: "Journal", url: journal)]

    static let foundLead = "Your Ionian Brain was found. Ionian Flow learns the names and terms in your notes. The notes are only read. Nothing leaves your Mac."
    static let generalLead = "Optional. Ionian Flow learns the names and terms in your notes. The notes are only read. Nothing leaves your Mac."
    static let noBrainLead = "Optional. An Ionian Brain is a folder of notes that you and your AI agents share. Connect yours and Ionian Flow learns your words. The notes are only read. Nothing leaves your Mac."
    static let awareLine = "Aware can propose to-dos from your meetings. You switch it on later, on its own page."
    static let plainLine = "Words are learned from this folder. Aware needs an Ionian Brain."

    static func input(found: URL? = brain, vaults: [VaultSweeper.Vault] = [], connected: URL? = nil, selected: URL? = nil,
                      picked: URL? = nil, pending: URL? = nil, unreadable: Bool = false, expanded: Bool = false,
                      brains: [URL] = [brain, work], asked: Asked = Asked()) -> BrainStepInput {
        BrainStepInput(home: home, foundBrain: found, knownVaults: vaults, connected: connected, selected: selected, picked: picked, pendingPick: pending,
                       unreadable: unreadable, expanded: expanded, isBrain: { asked.urls.append($0); return brains.contains($0) })
    }

    final class Asked { var urls: [URL] = [] }

    static func connectedLine(_ name: String) -> String {
        "Connected to \(name). The first scan runs in the background and can take a few minutes."
    }

    @Test func f1_1_foundBrainIsOneSelectedRecommendedRow() {
        let m = BrainStepModel.make(Self.input())
        #expect(m.rows == [.init(url: Self.brain, title: "brain", detail: "~/Ionian/brain", badge: "Recommended", selected: true)])
    }

    @Test func f1_2_leadButtonAndLinks() {
        let m = BrainStepModel.make(Self.input())
        #expect(m.lead == Self.foundLead)
        #expect(m.primaryTitle == "Connect")
        #expect(m.primaryAction == .connect(Self.brain))
        #expect(m.showsSkip)
        #expect(m.links == [.useAnotherFolder])
    }

    @Test func f1_6_modelOnlyAsksAboutTheFoldersItWasGiven() {
        let asked = Self.Asked()
        _ = BrainStepModel.make(Self.input(vaults: Self.vaults, selected: Self.work, picked: Self.work, expanded: true, asked: asked))
        let given: Set<URL> = [Self.brain, Self.work, Self.notes, Self.journal]
        #expect(!asked.urls.isEmpty)
        #expect(asked.urls.allSatisfy { given.contains($0) })
    }

    @Test func f1_7_awareLineAndNoOtherLine() {
        #expect(BrainStepModel.make(Self.input()).lines == [Self.awareLine])
    }

    @Test func f1_8_awareFolderStillWinsOverTheConnectedBrain() throws {
        let team = try FixtureBrain().root, mine = try FixtureBrain().root
        let none = FileManager.default.temporaryDirectory.appendingPathComponent("home-\(UUID().uuidString)")
        let found = BrainLocator.find(chosen: team, vault: mine, environment: [:], home: none, testDir: nil)
        #expect(found?.standardizedFileURL.path == team.standardizedFileURL.path)
    }

    @Test func f1_9_obsidianListingTheBrainShowsItOnce() {
        let all = Self.vaults + [VaultSweeper.Vault(name: "brain", url: Self.brain)]
        let m = BrainStepModel.make(Self.input(vaults: all, expanded: true))
        #expect(m.rows.map(\.title) == ["brain", "Notes", "Journal"])
    }

    @Test func f1_9_aSymlinkedPathIsTheSameFolder() throws {
        let real = try FixtureBrain().root
        let link = FileManager.default.temporaryDirectory.appendingPathComponent("link-\(UUID().uuidString)")
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: real)
        let all = [VaultSweeper.Vault(name: "alias", url: link)]
        let m = BrainStepModel.make(Self.input(found: real, vaults: all, expanded: true, brains: [real]))
        #expect(m.rows.count == 1)
    }

    @Test func f1_10_expandedListsVaultsAndSwapsTheLink() {
        let m = BrainStepModel.make(Self.input(vaults: Self.vaults, expanded: true))
        #expect(m.rows.map(\.title) == ["brain", "Notes", "Journal"])
        #expect(m.rows.map(\.selected) == [true, false, false])
        #expect(m.links == [.chooseFolder])
    }

    @Test func f1_10_collapsedHidesTheVaults() {
        let m = BrainStepModel.make(Self.input(vaults: Self.vaults))
        #expect(m.rows.map(\.title) == ["brain"])
        #expect(!m.isExpanded)
    }

    @Test func f1_11_selectingNotesOffersConnectWithNotes() {
        let m = BrainStepModel.make(Self.input(vaults: Self.vaults, selected: Self.notes, expanded: true))
        #expect(m.rows.map(\.selected) == [false, true, false])
        #expect(m.primaryTitle == "Connect")
        #expect(m.primaryAction == .connect(Self.notes))
        #expect(m.lines == [Self.plainLine])
    }

    // F2.1 replaces F1.12 (spec: "F2.1 replaces this scenario once F2 ships"): with no brain the list is collapsed, with the no-brain lead and three links.
    @Test func f2_1_noBrainIsCollapsedWithTheNoBrainLeadAndThreeLinks() {
        let m = BrainStepModel.make(Self.input(found: nil, vaults: Self.vaults))
        #expect(m.rows.isEmpty)
        #expect(m.lead == Self.noBrainLead)
        #expect(m.links == [.chooseYourBrain, .getBrain, .useAnotherFolder])
        #expect(m.links.map(\.title) == ["Choose your brain ›", "Get Ionian Brain ↗", "Use another folder ›"])
    }

    @Test func f2_2_noBrainPrimaryIsSkipWithoutSkipLink() {
        let m = BrainStepModel.make(Self.input(found: nil, vaults: Self.vaults))
        #expect(m.primaryTitle == "Skip")
        #expect(m.primaryAction == .next)
        #expect(!m.showsSkip)
    }

    @Test func f2_3_getBrainLinkUsesTheAwareConstants() {
        #expect(BrainStepModel.Link.getBrain.title == AwareApp.getBrainTitle)
        #expect(BrainStepModel.Link.getBrain.url == AwareApp.getBrainURL)
        #expect(BrainStepModel.Link.chooseYourBrain.url == nil)
    }

    @Test func f2_4_pickedBrainWithNoBrainFoundIsSelectedWithoutBadge() {
        let m = BrainStepModel.make(Self.input(found: nil, vaults: Self.vaults, selected: Self.work, picked: Self.work))
        #expect(m.rows.first { $0.url == Self.work } == .init(url: Self.work, title: "work", detail: "~/Notes/work", badge: nil, selected: true))
        #expect(m.primaryTitle == "Connect")
        #expect(m.primaryAction == .connect(Self.work))
        #expect(m.lead == Self.generalLead)
    }

    @Test func f2_5_connectingThePickedBrainConnectsOnce() {
        var connected: [URL] = [], next = 0
        let m = BrainStepModel.make(Self.input(found: nil, selected: Self.work, picked: Self.work))
        _ = BrainStepModel.perform(m.primaryAction, isReadable: { _ in true }, connectVault: { connected.append($0) }, goNext: { next += 1 })
        #expect(connected == [Self.work])
        #expect(next == 1)
    }

    @Test func f2_7_aVaultThatIsABrainHidesTheBrainLinks() {
        let work = VaultSweeper.Vault(name: "Work", url: Self.work)
        let m = BrainStepModel.make(Self.input(found: nil, vaults: [work], expanded: true))
        #expect(m.rows.map(\.title) == ["Work"])
        #expect(m.links == [.chooseFolder])
    }

    @Test func noBrainLinksStayWhileNoRowIsABrain() {
        let m = BrainStepModel.make(Self.input(found: nil, vaults: Self.vaults, expanded: true))
        #expect(m.rows.map(\.title) == ["Notes", "Journal"])
        #expect(m.links == [.chooseYourBrain, .getBrain, .chooseFolder])
    }

    @Test func f2_pickerAsksForTheBrainFolder() {
        let t = PickerTexts.brain
        #expect(t.title == "Choose your brain")
        #expect(t.message == "Pick the folder of your Ionian Brain. Ionian Flow only reads it.")
        #expect(t.prompt == "Choose")
    }

    @Test func f1_13_pickedBrainIsASelectedRowWithoutBadge() {
        let m = BrainStepModel.make(Self.input(vaults: Self.vaults, selected: Self.work, picked: Self.work, expanded: true))
        let row = m.rows.first { $0.url == Self.work }
        #expect(row == .init(url: Self.work, title: "work", detail: "~/Notes/work", badge: nil, selected: true))
        #expect(m.rows.first?.selected == false)
        #expect(m.rows.map(\.title) == ["brain", "work", "Notes", "Journal"])
    }

    @Test func f1_14_pickedPlainFolderShowsPlainLineAndConnect() {
        let m = BrainStepModel.make(Self.input(vaults: Self.vaults, selected: Self.ideas, picked: Self.ideas, expanded: true))
        #expect(m.rows.first { $0.url == Self.ideas }?.selected == true)
        #expect(m.lines == [Self.plainLine])
        #expect(m.primaryTitle == "Connect")
    }

    @Test func f1_16_unreadableNoticeReplacesTheLinesAndKeepsTheSelection() {
        let m = BrainStepModel.make(Self.input(selected: Self.brain, unreadable: true))
        #expect(m.notice == .init(text: "Ionian Flow cannot read this folder."))
        #expect(m.lines.isEmpty)
        #expect(m.rows.first?.selected == true)
        #expect(m.primaryTitle == "Connect")
    }

    @Test func f1_17_connectedPlainVaultIsSelectedAndTheListIsExpanded() {
        let m = BrainStepModel.make(Self.input(vaults: Self.vaults, connected: Self.journal))
        #expect(m.rows.map(\.title) == ["brain", "Notes", "Journal"])
        #expect(m.rows.map(\.selected) == [false, false, true])
        #expect(m.primaryTitle == "Continue")
        #expect(m.primaryAction == .next)
        #expect(!m.showsSkip)
        #expect(m.links == [.chooseFolder])
    }

    @Test func f1_18_connectedPlainVaultLeadAndLines() {
        let m = BrainStepModel.make(Self.input(vaults: Self.vaults, connected: Self.journal))
        #expect(m.lead == Self.generalLead)
        #expect(m.lines == [Self.connectedLine("Journal"), Self.plainLine])
    }

    @Test func f1_20_selectingTheBrainOverAConnectedFolderOffersConnect() {
        let m = BrainStepModel.make(Self.input(vaults: Self.vaults, connected: Self.journal, selected: Self.brain, expanded: true))
        #expect(m.rows.map(\.selected) == [true, false, false])
        #expect(m.primaryTitle == "Connect")
        #expect(m.primaryAction == .connect(Self.brain))
        #expect(m.showsSkip)
    }

    @Test func f1_22_connectedBrainReopens() {
        let m = BrainStepModel.make(Self.input(connected: Self.brain))
        #expect(m.rows.map(\.selected) == [true])
        #expect(m.lines == [Self.connectedLine("brain"), Self.awareLine])
        #expect(m.primaryTitle == "Continue")
        #expect(m.lead == Self.generalLead)
    }

    @Test func f1_23_connectedFolderThatIsNoVaultStillHasARow() {
        let old = Self.home.appendingPathComponent("Notes/old", isDirectory: true)
        let m = BrainStepModel.make(Self.input(found: nil, vaults: Self.vaults, connected: old))
        #expect(m.rows.map(\.title) == ["old", "Notes", "Journal"])
        #expect(m.rows.map(\.selected) == [true, false, false])
        #expect(m.primaryTitle == "Continue")
    }

    // perform

    @Test func linkTitlesAreTheSpecCopy() {
        #expect(BrainStepModel.Link.useAnotherFolder.title == "Use another folder ›")
        #expect(BrainStepModel.Link.chooseFolder.title == "Choose a folder ›")
    }

    @Test func guidePickerNoLongerSaysConnect() {
        let t = PickerTexts.notes
        #expect(t.title == "Choose a folder")
        #expect(t.message == "Pick a folder of Markdown notes. Ionian Flow only reads it.")
        #expect(t.prompt == "Choose")
    }

    @Test func f3_1_aPickThatIsNotABrainShowsTheNoticeAndKeepsTheSelection() {
        let m = BrainStepModel.make(Self.input(found: nil, vaults: Self.vaults, pending: Self.ideas))
        #expect(m.notice == .init(text: "This folder does not look like an Ionian Brain.", buttons: [.useAsNotesFolder, .pickAgain]))
        #expect(m.notice?.buttons.map(\.title) == ["Use as notes folder", "Pick again"])
        #expect(m.rows.isEmpty)
        #expect(m.primaryTitle == "Skip")
        #expect(m.lines.isEmpty)
    }

    @Test func f3_1_theSelectionFromBeforeThePickStays() {
        let m = BrainStepModel.make(Self.input(found: nil, selected: Self.work, picked: Self.work, pending: Self.ideas))
        #expect(m.rows.map(\.title) == ["work"])
        #expect(m.rows.first?.selected == true)
        #expect(m.primaryAction == .connect(Self.work))
    }

    @Test func f3_buttonsAndRowsOfTheNoticeNeverConnect() {
        var connected = 0
        let m = BrainStepModel.make(Self.input(found: nil, pending: Self.ideas))
        _ = BrainStepModel.perform(m.primaryAction, isReadable: { _ in true }, connectVault: { _ in connected += 1 }, goNext: {})
        #expect(connected == 0)
    }

    @Test func f1_3_connectConnectsOnceThenGoesNext() {
        var connected: [URL] = [], next = 0
        let ok = BrainStepModel.perform(.connect(Self.brain), isReadable: { _ in true }, connectVault: { connected.append($0) }, goNext: { next += 1 })
        #expect(ok)
        #expect(connected == [Self.brain])
        #expect(next == 1)
    }

    @Test func f1_16_unreadableFolderConnectsNothingAndStays() {
        var connected = 0, next = 0
        let ok = BrainStepModel.perform(.connect(Self.brain), isReadable: { _ in false }, connectVault: { _ in connected += 1 }, goNext: { next += 1 })
        #expect(!ok)
        #expect(connected == 0)
        #expect(next == 0)
    }

    @Test func f1_19_nextOnlyGoesNext() {
        var connected = 0, next = 0, checked = 0
        let ok = BrainStepModel.perform(.next, isReadable: { _ in checked += 1; return true }, connectVault: { _ in connected += 1 }, goNext: { next += 1 })
        #expect(ok)
        #expect(connected == 0)
        #expect(checked == 0)
        #expect(next == 1)
    }
}
}
