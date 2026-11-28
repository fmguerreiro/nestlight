import Foundation

struct Node: Identifiable {
    enum Action: Equatable {
        case app(URL)
        case command(executable: String, arguments: [String])
    }

    let id: String
    let label: String
    var action: Action? = nil

    var parent: String { id.lastIndex(of: ".").map { String(id[..<$0]) } ?? "" }
    var isConfirmation: Bool { id.hasSuffix(".confirm") }
}

private struct Entry: Decodable {
    let title: String
    let items: [Entry]?
    let command: [String]?
    let confirm: Bool?
    private let unknownKey: String?

    private struct Key: CodingKey, ExpressibleByStringLiteral {
        let stringValue: String
        var intValue: Int? { nil }

        init(stringValue: String) { self.stringValue = stringValue }
        init?(intValue: Int) { return nil }
        init(stringLiteral value: String) { self.init(stringValue: value) }
    }

    init(from decoder: Decoder) throws {
        let fields = try decoder.container(keyedBy: Key.self)
        title = try fields.decode(String.self, forKey: "title")
        items = try fields.decodeIfPresent([Entry].self, forKey: "items")
        command = try fields.decodeIfPresent([String].self, forKey: "command")
        confirm = try fields.decodeIfPresent(Bool.self, forKey: "confirm")
        unknownKey = fields.allKeys.lazy.map(\.stringValue).filter {
            switch $0 {
            case "title", "items", "command", "confirm": return false
            default: return true
            }
        }.min()
    }

    func append(to nodes: inout [Node], id: String, path: String) throws {
        if let unknownKey { throw ConfigError(path, "unknown field '\(unknownKey)'") }
        let label = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !label.isEmpty else { throw ConfigError(path, "title must not be blank") }
        switch (items, command) {
        case (.some(let children), nil):
            guard !children.isEmpty else { throw ConfigError(path, "items must not be empty") }
            guard confirm == nil else { throw ConfigError(path, "confirm applies only to commands") }
            nodes.append(Node(id: id, label: label))
            for (index, child) in children.enumerated() {
                try child.append(to: &nodes, id: "\(id).\(index)", path: "\(path).items[\(index)]")
            }
        case (nil, .some(let argv)):
            guard let executable = argv.first, executable.hasPrefix("/"),
                  argv.allSatisfy({ !$0.utf8.contains(0) }) else {
                throw ConfigError(path, "command must start with an absolute executable path and contain no NUL bytes")
            }
            let action = Node.Action.command(executable: executable, arguments: Array(argv.dropFirst()))
            if confirm == true {
                nodes.append(Node(id: id, label: label))
                nodes.append(Node(id: id + ".confirm", label: "Yes, \(label)", action: action))
            } else {
                nodes.append(Node(id: id, label: label, action: action))
            }
        default:
            throw ConfigError(path, "provide exactly one of items or command")
        }
    }
}

private struct ConfigError: LocalizedError {
    let errorDescription: String?

    init(_ path: String, _ message: String) {
        errorDescription = "\(path): \(message)"
    }
}

func commandNodes(from data: Data) throws -> [Node] {
    let entries = try JSONDecoder().decode([Entry].self, from: data)
    var nodes: [Node] = []
    for (index, entry) in entries.enumerated() {
        try entry.append(to: &nodes, id: "command-\(index)", path: "entry[\(index)]")
    }
    return nodes
}

func appNodes(in roots: [URL]) -> [Node] {
    func directories(in root: URL) -> [URL] {
        let files = (try? FileManager.default.contentsOfDirectory(
            at: root, includingPropertiesForKeys: [.isDirectoryKey], options: [.skipsHiddenFiles]
        )) ?? []
        return files.filter { url in
            let resolved = url.resolvingSymlinksInPath()
            return (try? resolved.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true
        }
    }

    var seen: Set<URL> = []
    var apps: [(label: String, url: URL)] = []
    func add(_ url: URL) {
        guard seen.insert(url.resolvingSymlinksInPath()).inserted else { return }
        apps.append((FileManager.default.displayName(atPath: url.path).removingAppSuffix, url))
    }
    for root in roots {
        for url in directories(in: root) {
            if url.pathExtension.lowercased() == "app" {
                add(url)
            } else {
                for child in directories(in: url) where child.pathExtension.lowercased() == "app" { add(child) }
            }
        }
    }
    apps.sort {
        let order = $0.label.localizedStandardCompare($1.label)
        return order == .orderedSame ? $0.url.path < $1.url.path : order == .orderedAscending
    }
    var nodes = [Node(id: "apps", label: "Apps")]
    for (index, app) in apps.enumerated() {
        nodes.append(Node(id: "apps.\(index)", label: app.label, action: .app(app.url)))
    }
    return nodes
}

private extension String {
    var removingAppSuffix: String { lowercased().hasSuffix(".app") ? String(dropLast(4)) : self }
}
