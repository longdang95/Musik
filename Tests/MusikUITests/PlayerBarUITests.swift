import XCTest

@MainActor
final class PlayerBarUITests: MusikUITestCase {
    func testPlayerBarVisibleWithCurrentTrack() {
        launchWithMockPlayer(isPlaying: true)

        navigateToHome()

        let pauseButton = app.buttons["Pause"].firstMatch
        XCTAssertTrue(
            waitForElement(pauseButton, timeout: 10),
            "Player bar should show Pause button while playing"
        )
    }
}
