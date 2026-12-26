import CoreAudio
import Foundation
import os

final class AggregateDeviceRegistry: Sendable {
    struct Device {
        let objectID: AudioObjectID
        let uid: String
    }

    static let shared = AggregateDeviceRegistry()

    private let liveUIDs = OSAllocatedUnfairLock(initialState: Set<String>())

    func claimUID(prefix: String) -> String {
        let uid = prefix + UUID().uuidString
        self.liveUIDs.withLock { _ = $0.insert(uid) }
        return uid
    }

    func release(_ uid: String) {
        self.liveUIDs.withLock { _ = $0.remove(uid) }
    }

    func orphans(among devices: [Device], prefix: String) -> [AudioObjectID] {
        let live = self.liveUIDs.withLock { $0 }
        return devices.filter { $0.uid.hasPrefix(prefix) && !live.contains($0.uid) }.map(\.objectID)
    }
}
