import SwiftUI

extension EnvironmentValues {
    @Entry var songTable: SongTableStyle?
}

struct SongTableStyle: Hashable {
    let columns: SongTableColumns
    let colors: WinampWindowColors
}

struct SongTable<Rows: View>: View {
    let columns: () -> SongTableColumns
    let rows: () -> Rows
    @Environment(\.winampSkin) private var skin

    init(_ columns: @autoclosure @escaping () -> SongTableColumns, @ViewBuilder rows: @escaping () -> Rows) {
        self.columns = columns
        self.rows = rows
    }

    var body: some View {
        if let skin {
            let table = SongTableStyle(columns: self.columns(), colors: skin.windowColors)
            Section {
                self.rows().environment(\.songTable, table)
            } header: {
                SongTableHeader(table: table)
            }
        } else {
            self.rows()
        }
    }
}

struct SongTableRowLayout: Layout {
    let columns: SongTableColumns
    let metrics: TextMetrics
    var rowHeight: CGFloat = 22

    func sizeThatFits(proposal: ProposedViewSize, subviews _: Subviews, cache _: inout ()) -> CGSize {
        CGSize(width: proposal.replacingUnspecifiedDimensions().width, height: self.metrics.scaled(self.rowHeight))
    }

    func placeSubviews(in bounds: CGRect, proposal _: ProposedViewSize, subviews: Subviews, cache _: inout ()) {
        var x = bounds.minX
        for (index, (subview, column)) in zip(subviews, self.columns.widths(in: bounds.width, metrics: self.metrics)).enumerated() {
            let width = index == subviews.count - 1 ? bounds.maxX - x : column
            subview.place(at: CGPoint(x: x, y: bounds.minY), proposal: ProposedViewSize(width: width, height: bounds.height))
            x += width
        }
    }
}

private struct SongTableHeader: View {
    let table: SongTableStyle
    @Environment(\.textMetrics) private var metrics

    var body: some View {
        let header = self.table.colors.header
        SongTableRowLayout(columns: self.table.columns, metrics: self.metrics, rowHeight: 18) {
            ForEach(self.table.columns.columns, id: \.self) { column in
                Text(verbatim: column.title)
                    .lineLimit(1)
                    .minimumScaleFactor(self.metrics.minimumScaleFactor)
                    .padding(.horizontal, SongTableColumns.padding)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: column == .time ? .trailing : .leading)
                    .background(alignment: .leading) { Self.edge(header.topEdge).frame(width: 1) }
                    .background(alignment: .trailing) { Self.edge(header.bottomEdge).frame(width: 1) }
            }
        }
        .font(self.metrics.font(11))
        .foregroundStyle(Self.edge(header.text))
        .background(alignment: .top) { Self.edge(header.topEdge).frame(height: 1) }
        .background(alignment: .bottom) { Self.edge(header.bottomEdge).frame(height: 1) }
        .background(Self.edge(header.background))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: self.table.columns.columns.filter { $0 != .number }.map(\.title).joined(separator: ", ")))
        .accessibilityAddTraits(.isHeader)
    }

    private static func edge(_ color: SkinColor) -> Color {
        Color(cgColor: color.cgColor)
    }
}

private extension SongTableColumns.Column {
    var title: String {
        switch self {
        case .number: "#"
        case .title: String(localized: "Title")
        case .artist: String(localized: "Artist")
        case .album: String(localized: "Album")
        case .time: String(localized: "Time")
        }
    }
}
