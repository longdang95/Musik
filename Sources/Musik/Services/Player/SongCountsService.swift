import Foundation
import Observation

@MainActor
@Observable
final class SongCountsService {
    private var loaded: (videoId: String, counts: SongCounts)?
    @ObservationIgnored private let client: any YouTubeClientProtocol

    init(client: any YouTubeClientProtocol) {
        self.client = client
    }

    func counts(for videoId: String?) -> SongCounts? {
        self.loaded.flatMap { $0.videoId == videoId ? $0.counts : nil }
    }

    func load(_ videoId: String) async {
        guard self.loaded?.videoId != videoId,
              let data = try? await self.client.getWatchNext(videoId: videoId),
              !Task.isCancelled
        else { return }
        self.loaded = (videoId, SongCounts(data, languageCode: SettingsManager.shared.contentLanguage.apiLanguageCode))
    }
}
