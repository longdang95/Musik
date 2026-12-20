import Observation

extension PlayerService {
    var currentTrack: Song? {
        get {
            self.access(keyPath: \.currentTrack)
            return self.currentTrackStorage
        }
        set {
            self.withMutation(keyPath: \.currentTrack) { self.currentTrackStorage = newValue }
        }
    }
}
