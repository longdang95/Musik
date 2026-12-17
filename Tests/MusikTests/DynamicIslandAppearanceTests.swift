import Testing
@testable import Musik

@Suite("Dynamic Island appearance")
struct DynamicIslandAppearanceTests {
    @Test("A fresh appearance is the original look")
    func defaults() {
        let appearance = DynamicIslandAppearance()
        #expect(appearance.background == .black)
        #expect(appearance.textColor == .white)
        #expect(appearance.captionSize == .standard)
        #expect(appearance.fontStyle == .standard)
    }

    @Test("Caption sizes are listed from 10 to 14 points, with the original 11 point size as Default")
    func captionSizes() {
        #expect(DynamicIslandCaptionSize.allCases.map(\.pointSize) == [10, 11, 13, 14])
        #expect(DynamicIslandCaptionSize.standard.pointSize == DynamicIslandLayout.captionFontSize)
    }

    @Test("Every option in each menu has its own name")
    func uniqueNames() {
        #expect(Set(DynamicIslandBackground.allCases.map(\.displayName)).count == DynamicIslandBackground.allCases.count)
        #expect(Set(DynamicIslandTextColor.allCases.map(\.displayName)).count == DynamicIslandTextColor.allCases.count)
        #expect(Set(DynamicIslandCaptionSize.allCases.map(\.displayName)).count == DynamicIslandCaptionSize.allCases.count)
        #expect(Set(DynamicIslandFontStyle.allCases.map(\.displayName)).count == DynamicIslandFontStyle.allCases.count)
    }
}
