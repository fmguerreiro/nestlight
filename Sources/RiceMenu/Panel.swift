import AppKit
import SwiftUI

private struct Palette {
    let background = Color(red: 26 / 255, green: 27 / 255, blue: 38 / 255)
    let foreground = Color(red: 192 / 255, green: 202 / 255, blue: 245 / 255)
    let accent = Color(red: 122 / 255, green: 162 / 255, blue: 247 / 255)
    let selection = Color(red: 41 / 255, green: 46 / 255, blue: 66 / 255)
}

struct FrostedBackground: NSViewRepresentable {
    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = .hudWindow
        view.blendingMode = .behindWindow
        view.state = .active
        return view
    }

    func updateNSView(_ view: NSVisualEffectView, context: Context) {}
}

struct RowIcon: View {
    let node: Node
    @State private var image: NSImage?

    var body: some View {
        Group {
            if let image {
                Image(nsImage: image).resizable().scaledToFit()
            } else {
                Image(systemName: symbol).font(.system(size: 16, weight: .medium))
            }
        }
        .frame(width: 24, height: 24)
        .accessibilityHidden(true)
        .onAppear {
            if case .app(let url) = node.action { image = NSWorkspace.shared.icon(forFile: url.path) }
        }
    }

    private var symbol: String {
        switch node.id {
        case "apps": return "square.grid.2x2"
        default: return node.action != nil ? "arrow.turn.down.right" : "folder"
        }
    }
}

struct MenuCard: View {
    @ObservedObject var menu: Menu
    private let palette = Palette()
    @FocusState private var searchFocused: Bool
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    static let inset: CGFloat = 16
    static let headerHeight: CGFloat = 42
    static let rowHeight: CGFloat = 46
    static let gap: CGFloat = 4
    static let headerGap: CGFloat = 8
    static let chrome = 2 * inset + headerHeight + headerGap

    static func listHeight(_ count: Int, limit: CGFloat) -> CGFloat {
        min(CGFloat(max(count, 1)) * (rowHeight + gap) - gap, limit)
    }

    let listLimit: CGFloat

    var body: some View {
        VStack(spacing: Self.headerGap) {
            searchBar
            results.frame(height: Self.listHeight(menu.rows.count, limit: listLimit))
        }
        .padding(Self.inset)
        .foregroundStyle(palette.foreground)
        .background {
            if !reduceTransparency { FrostedBackground() }
            palette.background.opacity(reduceTransparency ? 1 : 0.84)
        }
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .overlay {
            RoundedRectangle(cornerRadius: 12).strokeBorder(palette.accent.opacity(0.8), lineWidth: 1)
                .allowsHitTesting(false)
        }
        .preferredColorScheme(.dark)
        .onAppear { searchFocused = true }
    }

    private var searchBar: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass").foregroundStyle(palette.accent).accessibilityHidden(true)
            TextField("Search", text: $menu.query,
                      prompt: Text(menu.level.isEmpty ? "Search apps and actions" : "Search \(menu.title)")
                        .foregroundStyle(palette.foreground.opacity(0.66)))
                .textFieldStyle(.plain)
                .font(.system(size: 14))
                .focused($searchFocused)
            Button(action: menu.back) {
                Text("esc").font(.system(size: 11, weight: .medium, design: .monospaced))
                    .padding(.horizontal, 6).padding(.vertical, 3)
                    .background(palette.foreground.opacity(0.09), in: RoundedRectangle(cornerRadius: 4))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Back or close")
        }
        .padding(.horizontal, 11)
        .frame(height: Self.headerHeight)
        .background(palette.foreground.opacity(0.06), in: RoundedRectangle(cornerRadius: 6))
    }

    private var results: some View {
        ScrollViewReader { scroll in
            ScrollView {
                LazyVStack(spacing: Self.gap) {
                    if menu.rows.isEmpty {
                        Text(menu.query.isEmpty ? "Nothing in \(menu.title)" : "No matches")
                            .font(.system(size: 13))
                            .foregroundStyle(palette.foreground.opacity(0.7))
                            .frame(maxWidth: .infinity, minHeight: Self.rowHeight, alignment: .leading)
                            .padding(.horizontal, 11)
                    }
                    ForEach(menu.rows) { row in result(row).id(row.id) }
                }
            }
            .scrollIndicators(.hidden)
            .onChange(of: menu.selected) { _, id in if let id { scroll.scrollTo(id) } }
        }
    }

    private func result(_ row: ResultRow) -> some View {
        let active = menu.selected == row.id
        return Button { menu.choose(row.id) } label: {
            HStack(spacing: 11) {
                RowIcon(node: row.node).foregroundStyle(palette.accent)
                VStack(alignment: .leading, spacing: 1) {
                    Text(row.node.label).font(.system(size: 14, weight: .medium))
                        .foregroundStyle(active ? palette.accent : palette.foreground)
                    if !row.trail.isEmpty {
                        Text(row.trail).font(.system(size: 11))
                            .foregroundStyle(palette.foreground.opacity(0.66))
                    }
                }
                .lineLimit(1)
                Spacer(minLength: 4)
                if row.node.action == nil {
                    Image(systemName: "chevron.right").font(.system(size: 10, weight: .semibold))
                        .accessibilityHidden(true)
                }
            }
            .padding(.horizontal, 11)
            .frame(height: Self.rowHeight)
            .background(alignment: .leading) {
                if active {
                    ZStack(alignment: .leading) {
                        palette.selection
                        palette.accent.frame(width: 4)
                    }
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 6))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(active ? .isSelected : [])
    }
}

final class FloatingPanel: NSPanel, NSWindowDelegate {
    override var canBecomeKey: Bool { true }

    func windowDidResignKey(_ notification: Notification) {
        NSApp.terminate(nil)
    }
}

func showMenu(_ menu: Menu, on screen: NSScreen) {
    let available = screen.visibleFrame.insetBy(dx: 12, dy: 12)
    let width = min(350, available.width)
    let top = available.maxY - 24
    let listLimit = min(323, top - available.minY - MenuCard.chrome)
    let panel = FloatingPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel],
                              backing: .buffered, defer: false)
    panel.title = "Rice Menu"
    panel.level = .floating
    panel.collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary, .transient, .ignoresCycle]
    panel.isOpaque = false
    panel.backgroundColor = .clear
    panel.hasShadow = true
    panel.delegate = panel
    panel.contentView = NSHostingView(rootView: MenuCard(menu: menu, listLimit: listLimit))

    let resize = menu.$rows.sink { [weak panel] rows in
        let height = MenuCard.chrome + MenuCard.listHeight(rows.count, limit: listLimit)
        panel?.setFrame(NSRect(x: available.midX - width / 2, y: top - height,
                               width: width, height: height), display: true)
    }
    let monitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .leftMouseDown]) { event in
        if event.type == .leftMouseDown {
            let resultsTop = panel.contentLayoutRect.maxY - MenuCard.inset - MenuCard.headerHeight - MenuCard.headerGap
            if event.window === panel, event.clickCount > 1, event.locationInWindow.y < resultsTop,
               menu.rows.contains(where: \.node.isConfirmation) { return nil }
            return event
        }
        if let editor = panel.firstResponder as? NSTextView, editor.hasMarkedText() { return event }
        let modifiers = event.modifierFlags.intersection([.command, .option, .control, .shift])
        if !modifiers.isEmpty { return event }
        switch event.keyCode {
        case 53: menu.back()
        case 36, 76: if !event.isARepeat { menu.choose(menu.selected) }
        case 125: menu.move(1)
        case 126: menu.move(-1)
        default: return event
        }
        return nil
    }
    panel.makeKeyAndOrderFront(nil)
    withExtendedLifetime((panel, resize, monitor)) { NSApp.run() }
}
