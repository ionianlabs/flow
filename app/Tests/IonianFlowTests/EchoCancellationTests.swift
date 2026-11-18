import Foundation
import Testing
@testable import IonianFlow

extension IonianFlowTests {
@Suite struct EchoCancellationChecks {
    // Voice processing degrades the mic for every app, so a call app using the mic always wins.
    @Test func neverWhileAnotherAppRecords() {
        #expect(AudioDevices.mayCancelEcho(setting: true, speakers: true, micInUseElsewhere: false))
        #expect(!AudioDevices.mayCancelEcho(setting: true, speakers: true, micInUseElsewhere: true))
        #expect(!AudioDevices.mayCancelEcho(setting: true, speakers: false, micInUseElsewhere: false))
        #expect(!AudioDevices.mayCancelEcho(setting: false, speakers: true, micInUseElsewhere: false))
    }
}
}
