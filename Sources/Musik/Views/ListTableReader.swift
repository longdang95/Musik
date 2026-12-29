import AppKit
import SwiftUI

@MainActor
final class ListTable {
    fileprivate(set) weak var view: NSTableView?

    var visibleRows: Range<Int> {
        self.view.flatMap { Range($0.rows(in: $0.visibleRect)) } ?? 0 ..< 0
    }
}

struct ListTableReader: NSViewRepresentable {
    let table: ListTable

    func makeNSView(context _: Context) -> ListTableReaderView {
        ListTableReaderView(self.table)
    }

    func updateNSView(_: ListTableReaderView, context _: Context) {
        _ = self.table
    }
}

final class ListTableReaderView: NSView {
    private let table: ListTable

    init(_ table: ListTable) {
        self.table = table
        super.init(frame: .zero)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        nil
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if let table = self.enclosingScrollView?.documentView as? NSTableView {
            self.table.view = table
        }
    }
}
