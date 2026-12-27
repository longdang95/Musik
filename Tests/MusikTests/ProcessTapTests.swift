import CoreAudio
import Foundation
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

    @Test("Two captures run at once: starting one spares the other, and only leftovers are cleaned up")
    func cleanupSparesLiveCaptures() {
        let registry = AggregateDeviceRegistry()
        let prefix = ProcessTap.Purpose.visualizer.aggregateUIDPrefix
        let island = registry.claimUID(prefix: prefix)
        let winamp = registry.claimUID(prefix: prefix)
        let devices = [
            AggregateDeviceRegistry.Device(objectID: 1, uid: island),
            AggregateDeviceRegistry.Device(objectID: 2, uid: winamp),
            AggregateDeviceRegistry.Device(objectID: 3, uid: prefix + "left-by-a-crash"),
            AggregateDeviceRegistry.Device(objectID: 4, uid: "BuiltInSpeakerDevice"),
            AggregateDeviceRegistry.Device(objectID: 5, uid: ProcessTap.Purpose.equalizer.aggregateUIDPrefix + "left-by-a-crash"),
        ]
        #expect(island != winamp)
        #expect(registry.orphans(among: devices, prefix: prefix) == [3])

        registry.release(island)
        #expect(registry.orphans(among: devices, prefix: prefix) == [1, 3])
    }

    @Test("The island listens to the player that is making the sound")
    @MainActor
    func audioSourceFollowsPlayback() async {
        let harness = PlayerHarness()
        defer { harness.tearDown() }
        let player = harness.player
        #expect(player.audioSource == .web)
        player.transport.nativeQuality = { .auto }
        player.transport.resolveAudio = { _, _ in
            try await Task.sleep(for: .seconds(10))
            throw URLError(.timedOut)
        }
        await player.playQueue(PlayerHarness.songs("a"), startingAt: 0)
        #expect(player.audioSource == .native)
        player.transport.fallbackToWeb(.stalled)
        #expect(player.audioSource == .web)
        player.transport.stop()
    }
}
