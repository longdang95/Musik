import SwiftUI

struct PageHistory {
    private(set) var path = NavigationPath()
    private var undone: [NavigationPath] = []

    var canGoForward: Bool {
        !self.undone.isEmpty
    }

    mutating func show(_ path: NavigationPath) {
        guard path != self.path else { return }
        var earlier = self.path
        var left: [NavigationPath] = []
        while earlier.count > path.count {
            left.append(earlier)
            earlier.removeLast()
        }
        self.undone = earlier == path ? self.undone + left : []
        self.path = path
    }

    mutating func clearForward() {
        self.undone = []
    }

    mutating func goBack() {
        guard !self.path.isEmpty else { return }
        var path = self.path
        path.removeLast()
        self.show(path)
    }

    mutating func goForward() {
        guard let next = self.undone.popLast() else { return }
        self.path = next
    }
}
