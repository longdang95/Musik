import CoreAudio
import Testing
@testable import Musik

@Suite(.tags(.service))
struct ProcessTapTests {
    @Test("Only WebKit processes provably owned by Musik are tapped", arguments: [
        (ProcessTap.Candidate(objectID: 1, pid: 201, parentPID: 42, names: []), true),
        (ProcessTap.Candidate(objectID: 2, pid: 301, parentPID: -1, names: []), true),
        (ProcessTap.Candidate(objectID: 3, pid: 501, parentPID: -1, names: ["Musik Web Content"]), true),
        (ProcessTap.Candidate(objectID: 4, pid: 601, parentPID: -1, names: ["Safari Networking", "musik Networking"]), true),
        (ProcessTap.Candidate(objectID: 5, pid: 401, parentPID: 999, names: ["Safari Web Content"]), false),
        (ProcessTap.Candidate(objectID: 6, pid: -1, parentPID: 42, names: []), false),
    ])
    func ownership(candidate: ProcessTap.Candidate, owned: Bool) {
        let result = ProcessTap.owned([candidate], ourPID: 42, childPIDs: [301], hostNames: ["Musik"])
        #expect(result == (owned ? [candidate.objectID] : []))
    }

    @Test("A visualizer tap observes audio without muting playback")
    func visualizerDoesNotMute() {
        #expect(ProcessTap.Purpose.visualizer.muteBehavior == .unmuted)
        #expect(ProcessTap.Purpose.equalizer.muteBehavior == .mutedWhenTapped)
        #expect(ProcessTap.Purpose.visualizer.aggregateUIDPrefix != ProcessTap.Purpose.equalizer.aggregateUIDPrefix)
    }
    @Test("The island visualizer hears native and web playback, while the equalizer hears only web playback")
    func nativePlaybackSources() {
        #expect(ProcessTap.sources(for: .visualizer, webKit: [1, 2], native: 9) == [1, 2, 9])
        #expect(ProcessTap.sources(for: .visualizer, webKit: [], native: 9) == [9])
        #expect(ProcessTap.sources(for: .visualizer, webKit: [1], native: nil) == [1])
        #expect(ProcessTap.sources(for: .equalizer, webKit: [1, 2], native: 9) == [1, 2])
    }
}
