import Foundation
import Combine

struct ResultRow: Identifiable {
    let node: Node
    let trail: String
    var id: String { node.id }
}

final class Menu: ObservableObject {
    private let nodes: [Node]
    private let byID: [String: Node]
    private let children: [String: [Node]]
    private var history: [String]
    private let finish: (Node.Action?) -> Void

    @Published private(set) var rows: [ResultRow] = []
    @Published var selected: String?
    @Published var query = "" { didSet { refresh() } }

    var level: String { history.last ?? "" }
    var title: String { byID[level]?.label ?? "Nestlight" }

    init(nodes: [Node], finish: @escaping (Node.Action?) -> Void) {
        self.nodes = nodes
        self.finish = finish
        byID = Dictionary(uniqueKeysWithValues: nodes.map { ($0.id, $0) })
        children = Dictionary(grouping: nodes, by: \.parent)
        history = []
        refresh()
    }

    private func trail(to node: Node) -> String {
        var labels: [String] = []
        var parent = node.parent
        while parent != level, let ancestor = byID[parent] {
            labels.append(ancestor.label)
            parent = ancestor.parent
        }
        return labels.reversed().joined(separator: " › ")
    }

    private func refresh() {
        let words = query.split(whereSeparator: \.isWhitespace).map(String.init)
        if words.isEmpty {
            rows = (children[level] ?? []).map { ResultRow(node: $0, trail: "") }
        } else {
            let prefix = level.isEmpty ? "" : level + "."
            let fuzzyQuery = words.joined().lowercased()
            var titleMatches: [ResultRow] = []
            var otherMatches: [ResultRow] = []
            for node in nodes where node.id.hasPrefix(prefix) && !node.isConfirmation {
                let detail = trail(to: node)
                let row = ResultRow(node: node, trail: detail)
                if words.allSatisfy({ node.label.localizedStandardContains($0) }) {
                    titleMatches.append(row)
                } else {
                    let searchable = detail + " " + node.label
                    if words.allSatisfy({ searchable.localizedStandardContains($0) })
                        || fuzzyMatch(fuzzyQuery, in: node.label) {
                        otherMatches.append(row)
                    }
                }
            }
            rows = titleMatches + otherMatches
        }
        selected = rows.first?.id
    }

    func move(_ offset: Int) {
        guard let selected, let index = rows.firstIndex(where: { $0.id == selected }) else { return }
        self.selected = rows[min(max(0, index + offset), rows.count - 1)].id
    }

    func choose(_ id: String?) {
        guard let id, let node = rows.first(where: { $0.id == id })?.node else { return }
        if let action = node.action {
            finish(action)
        } else {
            history.append(id)
            query = ""
        }
    }

    func back() {
        guard history.popLast() != nil else { finish(nil); return }
        query = ""
    }
}

private func fuzzyMatch(_ query: String, in label: String) -> Bool {
    var letters = query.makeIterator()
    var next = letters.next()
    for letter in label.lowercased() where next == letter {
        next = letters.next()
        if next == nil { return true }
    }
    return false
}
