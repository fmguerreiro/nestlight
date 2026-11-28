import Foundation
import XCTest
@testable import Nestlight

final class NestlightTests: XCTestCase {
    func testRootSearchFindsNestedCommandWithLiteralArguments() throws {
        let nodes = try commandNodes(from: Data(#"""
            [{"title":"Work","items":[
                {"title":"Open notes","command":["/usr/bin/open","/Users/example/Work notes","$HOME; literal"]}
            ]}]
            """#.utf8))
        var chosen: Node.Action?
        let menu = Menu(nodes: nodes) { chosen = $0 }
        XCTAssertEqual(menu.rows.map(\.node.label), ["Work"])
        menu.query = "work notes"
        let result = try XCTUnwrap(menu.rows.first)
        XCTAssertEqual(result.node.label, "Open notes")
        XCTAssertEqual(result.trail, "Work")
        menu.choose(result.id)
        XCTAssertEqual(chosen, .command(executable: "/usr/bin/open", arguments: ["/Users/example/Work notes", "$HOME; literal"]))
    }

    func testConfirmationRequiresEnteringItsMenu() throws {
        let nodes = try commandNodes(from: Data(#"""
            [{"title":"Run example","command":["/usr/bin/true"],"confirm":true},
             {"title":"Other","items":[{"title":"Read","command":["/usr/bin/true"]}]}]
            """#.utf8))
        var dispatched: Node.Action?
        let menu = Menu(nodes: nodes) { dispatched = $0 }
        menu.query = "example"
        let result = try XCTUnwrap(menu.rows.first)
        XCTAssertEqual(menu.rows.map(\.node.label), ["Run example"])
        menu.choose(result.id)
        let confirmation = try XCTUnwrap(menu.rows.first)
        XCTAssertEqual(confirmation.node.label, "Yes, Run example")
        XCTAssertNil(dispatched)
        menu.back()
        menu.choose(confirmation.id)
        XCTAssertNil(dispatched)
        menu.choose(result.id)
        menu.choose(confirmation.id)
        XCTAssertEqual(dispatched, .command(executable: "/usr/bin/true", arguments: []))
    }

    func testInvalidNestedCommandNamesItsLocation() {
        let data = Data(#"[{"title":"Work","items":[{"title":"Notes","command":["open","notes"]}]}]"#.utf8)
        XCTAssertThrowsError(try commandNodes(from: data)) { error in
            XCTAssertEqual(error.localizedDescription,
                           "entry[0].items[0]: command must start with an absolute executable path and contain no NUL bytes")
        }
    }

    func testMisspelledConfirmationDoesNotProduceAnImmediateCommand() {
        let data = Data(#"[{"title":"Run example","command":["/usr/bin/true"],"confrim":true}]"#.utf8)
        XCTAssertThrowsError(try commandNodes(from: data)) { error in
            XCTAssertEqual(error.localizedDescription, "entry[0]: unknown field 'confrim'")
        }
    }

    func testAppSearchIncludesUtilitiesButNotDeeperOrHiddenBundles() throws {
        let files = FileManager.default
        let root = files.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? files.removeItem(at: root) }
        for path in ["Alpha.app", "Utilities/Beta.app", "Utilities/More/Gamma.app", ".Hidden.app"] {
            try files.createDirectory(at: root.appendingPathComponent(path), withIntermediateDirectories: true)
        }
        XCTAssertEqual(appNodes(in: [root, root]).map(\.label), ["Apps", "Alpha", "Beta"])
    }
}
