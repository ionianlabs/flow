import Foundation
import Testing
@testable import IonianFlow

extension IonianFlowTests {
@Suite struct BrainStepSessionChecks {
    typealias M = BrainStepModelChecks

    final class Disk { var context: BrainStepSession.Context
        init(_ c: BrainStepSession.Context) { context = c } }

    func session(_ disk: Disk, state: BrainStepState = BrainStepState()) -> BrainStepSession {
        BrainStepSession(home: M.home, isBrain: { [M.brain, M.work].contains($0) }, state: state, load: { disk.context })
    }

    var start: BrainStepSession.Context { .init(foundBrain: M.brain, knownVaults: M.vaults, connected: nil) }

    @Test func f1_17_reopenedGuideShowsWhatIsConnectedNow() {
        let disk = Disk(start)
        let s = session(disk)
        s.didConnect(M.notes)  // the user connected Notes in the guide
        s.windowShown(wasVisible: true)  // still on screen: kept
        disk.context.connected = M.journal  // changed elsewhere, for example on the Vocabulary page
        s.windowShown(wasVisible: false)
        #expect(s.model.rows.first { $0.selected }?.url == M.journal)
    }

    @Test func reopenedGuideSeesANewBrainAndNewVaults() {
        let disk = Disk(.init(foundBrain: nil, knownVaults: [], connected: nil))
        let s = session(disk)
        disk.context = start
        s.windowShown(wasVisible: false)
        #expect(s.model.rows.map(\.title) == ["brain"])
        #expect(s.model.primaryTitle == "Connect")
    }

    @Test func reopenedGuideStartsTheStepAfresh() {
        let disk = Disk(start)
        let s = session(disk)
        s.select(M.ideas, picked: true)
        s.showOthers()
        s.connectFailed()
        s.windowShown(wasVisible: false)
        #expect(s.state == BrainStepState())
    }

    @Test func broughtToTheFrontKeepsTheStep() {
        let disk = Disk(start)
        let s = session(disk)
        s.select(M.ideas, picked: true)
        s.windowShown(wasVisible: true)
        #expect(s.state.selected == M.ideas)
        #expect(s.state.picked == M.ideas)
    }

    @Test func selectingKeepsTheListExpanded() {
        let disk = Disk(.init(foundBrain: M.brain, knownVaults: M.vaults, connected: M.journal))
        let s = session(disk)
        s.select(M.brain)  // F1.20: the list stays open
        #expect(s.model.rows.map(\.title) == ["brain", "Notes", "Journal"])
    }

    @Test func aPickIsKeptAsARowAndSelected() {
        let s = session(Disk(start))
        s.select(M.ideas, picked: true)
        #expect(s.state.selected == M.ideas)
        #expect(s.model.rows.map(\.title) == ["brain", "ideas", "Notes", "Journal"])
    }

    @Test func f1_16_aFailedConnectShowsTheNoticeUntilTheNextSelection() {
        let s = session(Disk(start))
        s.select(M.brain)
        s.connectFailed()
        #expect(s.model.notice != nil)
        #expect(s.state.selected == M.brain)
        s.select(M.brain)
        #expect(s.model.notice == nil)
    }

    @Test func f1_16_backClearsTheNotice() {
        let s = session(Disk(start))
        s.connectFailed()
        s.clearNotice()
        #expect(s.model.notice == nil)
    }

    var noBrain: BrainStepSession.Context { .init(foundBrain: nil, knownVaults: [], connected: nil) }

    @Test func f2_4_aPickedBrainIsSelectedAtOnce() {
        let s = session(Disk(noBrain))
        s.pick(M.work, mustBeBrain: true)
        #expect(s.model.rows == [.init(url: M.work, title: "work", detail: "~/Notes/work", badge: nil, selected: true)])
        #expect(s.model.notice == nil)
    }

    @Test func f3_1_aPickThatIsNotABrainWaitsAndChangesNoRow() {
        let s = session(Disk(noBrain))
        s.pick(M.ideas, mustBeBrain: true)
        #expect(s.model.notice?.buttons == [.useAsNotesFolder, .pickAgain])
        #expect(s.model.rows.isEmpty)
        #expect(s.model.primaryTitle == "Skip")
    }

    @Test func f1_14_chooseAFolderTakesANonBrainAtOnce() {
        let s = session(Disk(noBrain))
        s.pick(M.ideas, mustBeBrain: false)
        #expect(s.model.notice == nil)
        #expect(s.model.rows.map(\.title) == ["ideas"])
        #expect(s.model.primaryTitle == "Connect")
    }

    @Test func f3_2_useAsNotesFolderMakesItASelectedRow() {
        let s = session(Disk(noBrain))
        s.pick(M.ideas, mustBeBrain: true)
        s.useAsNotesFolder()
        #expect(s.model.notice == nil)
        #expect(s.model.rows == [.init(url: M.ideas, title: "ideas", detail: "~/Notes/ideas", badge: nil, selected: true)])
        #expect(s.model.lines == [M.plainLine])
        #expect(s.model.primaryTitle == "Connect")
        #expect(s.model.primaryAction == .connect(M.ideas))
    }

    @Test func f3_3_pickAgainDropsTheEarlierPick() {
        let s = session(Disk(noBrain))
        s.pick(M.ideas, mustBeBrain: true)
        s.pickAgain()
        #expect(s.model.notice == nil)
        #expect(s.state.pendingPick == nil)
        #expect(s.state.picked == nil)
    }

    @Test func f3_theNoticeClearsOnTheNextSelectionPickOrBack() {
        let s = session(Disk(.init(foundBrain: nil, knownVaults: M.vaults, connected: nil)))
        s.pick(M.ideas, mustBeBrain: true)
        s.select(M.notes)
        #expect(s.model.notice == nil)
        s.pick(M.ideas, mustBeBrain: true)
        s.pick(M.work, mustBeBrain: true)
        #expect(s.model.notice == nil)
        s.pick(M.ideas, mustBeBrain: true)
        s.clearNotice()
        #expect(s.model.notice == nil)
    }

    @Test func f3_aNewNotBrainPickClearsTheUnreadableNotice() {
        let s = session(Disk(noBrain))
        s.connectFailed()
        s.pick(M.ideas, mustBeBrain: true)
        #expect(s.model.notice?.buttons == [.useAsNotesFolder, .pickAgain])
    }
}
}
