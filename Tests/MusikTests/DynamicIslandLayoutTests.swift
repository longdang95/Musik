import CoreGraphics
import Testing
@testable import Musik

@Suite("Dynamic Island layout", .tags(.model))
struct DynamicIslandLayoutTests {
    private let macBook = DynamicIslandDisplay(
        frame: CGRect(x: 0, y: 0, width: 1512, height: 982), menuBarHeight: 33, notchWidth: 185, isBuiltIn: true
    )
    private let ultrafine = DynamicIslandDisplay(
        frame: CGRect(x: 1512, y: -710, width: 3008, height: 1692), menuBarHeight: 25, isBuiltIn: false
    )
    private let sideMonitor = DynamicIslandDisplay(
        frame: CGRect(x: -1920, y: 0, width: 1920, height: 1080), menuBarHeight: 25, isBuiltIn: false
    )

    @Test("The island goes to the largest external display, and to the built-in one only when it is alone")
    func displayChoice() {
        #expect(DynamicIslandDisplay.preferred(in: [self.macBook, self.sideMonitor, self.ultrafine]) == self.ultrafine)
        #expect(DynamicIslandDisplay.preferred(in: [self.macBook, self.sideMonitor]) == self.sideMonitor)
        #expect(DynamicIslandDisplay.preferred(in: [self.macBook]) == self.macBook)
        #expect(DynamicIslandDisplay.preferred(in: []) == nil)
    }

    @Test("On an external display the collapsed island sits inside the menu bar, centered at the top of that screen")
    func externalDisplay() {
        let layout = DynamicIslandLayout(display: self.ultrafine)
        let top = layout.panelFrame.maxY - layout.compactTopInset
        #expect(layout.panelFrame.midX == 3016)
        #expect(top < 982)
        #expect(top - layout.compactSize.height > 982 - 25)
        #expect(layout.notchSize == .zero)
    }

    @Test("The open island floats below the screen edge and fits its panel with room for the shadow")
    func openIslandFitsPanel() {
        let layout = DynamicIslandLayout(display: self.ultrafine)
        #expect(layout.expandedTopInset > layout.compactTopInset)
        #expect(layout.panelFrame.width > layout.expandedSize.width)
        #expect(layout.panelFrame.height > layout.expandedTopInset + layout.expandedSize.height)
    }

    @Test("The panel reaches past the top edge, so a pointer pushed against the edge lands on the island")
    func panelOverlapsScreenEdge() {
        #expect(DynamicIslandLayout(display: self.ultrafine).panelFrame.maxY == 983)
        #expect(DynamicIslandLayout(display: self.macBook).panelFrame.maxY == 983)
    }

    @Test("On a display with a notch the island wraps the notch and opens below it")
    func notchedDisplay() {
        let layout = DynamicIslandLayout(display: self.macBook)
        #expect(layout.panelFrame.midX == 756)
        #expect(layout.panelFrame.maxY - layout.compactTopInset == 982)
        #expect(layout.panelFrame.maxY - layout.expandedTopInset == 982)
        #expect(layout.notchSize == CGSize(width: 185, height: 33))
        #expect(layout.compactSize.width > 185)
        #expect(layout.compactSize.height == 33)
        #expect(layout.expandedSize.height == DynamicIslandLayout(display: self.ultrafine).expandedSize.height + 33)
    }

    @Test("A menu bar that hides itself leaves the collapsed island at its usual size")
    func hiddenMenuBar() {
        let hidden = DynamicIslandDisplay(frame: self.ultrafine.frame, menuBarHeight: 0, isBuiltIn: false)
        let standard = DynamicIslandDisplay(frame: self.ultrafine.frame, menuBarHeight: 24, isBuiltIn: false)
        #expect(DynamicIslandLayout(display: hidden) == DynamicIslandLayout(display: standard))
    }

    @Test("The collapsed island grows to fit the song's longest line, but never past the open island or around a notch")
    func compactWidthFitsText() {
        let layout = DynamicIslandLayout(display: self.ultrafine)
        let longLine = "Waiting for the night to come around again"
        #expect(layout.compactWidth(fitting: []) == layout.compactSize.width)
        #expect(layout.compactWidth(fitting: ["Song • Artist", "Oh"]) == layout.compactSize.width)
        #expect(layout.compactWidth(fitting: ["Oh", longLine]) > layout.compactSize.width)
        #expect(layout.compactWidth(fitting: ["Oh", longLine]) < layout.expandedSize.width)
        #expect(layout.compactWidth(fitting: [longLine + longLine]) == layout.expandedSize.width)

        let notched = DynamicIslandLayout(display: self.macBook)
        #expect(notched.compactWidth(fitting: [longLine]) == notched.compactSize.width)
    }

    @Test("More equalizer bars widen the island, evenly around a notch, without taking room from the text")
    func compactWidthFitsBars() {
        let few = DynamicIslandEqualizerStyle(barCount: 10).width
        let many = DynamicIslandEqualizerStyle(barCount: 30).width
        let line = "Waiting for the night to come around"
        let layout = DynamicIslandLayout(display: self.ultrafine)
        let growth = DynamicIslandLayout.trailingInset(indicatorWidth: many) - DynamicIslandLayout.trailingInset(indicatorWidth: few)
        #expect(growth == many - few)
        #expect(layout.compactWidth(fitting: [line], indicatorWidth: many) - layout.compactWidth(fitting: [line], indicatorWidth: few) == growth)

        let notched = DynamicIslandLayout(display: self.macBook)
        let wing = (notched.compactWidth(fitting: [], indicatorWidth: many) - 185) / 2
        #expect(wing >= DynamicIslandLayout.indicatorInset + many)
        #expect(notched.compactWidth(fitting: [], indicatorWidth: many) <= notched.expandedSize.width)
    }

    @Test("The open island is never narrower than the collapsed one, even around a wide notch, and still fits its panel")
    func openIslandCoversCollapsedIsland() {
        let wideNotch = DynamicIslandDisplay(
            frame: CGRect(x: 0, y: 0, width: 1800, height: 1169), menuBarHeight: 39, notchWidth: 220, isBuiltIn: true
        )
        let layout = DynamicIslandLayout(display: wideNotch)
        let collapsed = layout.compactWidth(fitting: [], indicatorWidth: DynamicIslandEqualizerStyle(barCount: 30).width)
        #expect(collapsed > layout.expandedSize.width)
        #expect(layout.openSize(compactWidth: collapsed).width == collapsed)
        #expect(collapsed <= layout.panelFrame.width)
        #expect(layout.openSize(compactWidth: 240) == layout.expandedSize)
    }

    @Test("A larger or wider caption font widens the collapsed island so the line still fits")
    func compactWidthFollowsCaptionFont() {
        let layout = DynamicIslandLayout(display: self.ultrafine)
        let line = "Waiting for the night to come around again"
        let standard = layout.compactWidth(fitting: [line])
        #expect(layout.compactWidth(fitting: [line], font: DynamicIslandLayout.captionFont(size: 14, design: .default)) > standard)
        #expect(layout.compactWidth(fitting: [line], font: DynamicIslandLayout.captionFont(size: 11, design: .monospaced)) > standard)
        #expect(layout.compactWidth(fitting: ["Oh"], font: DynamicIslandLayout.captionFont(size: 14, design: .default)) == layout.compactSize.width)
    }
}
