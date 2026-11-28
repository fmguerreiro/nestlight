import AppKit

let usage = "Usage: rice-menu [--config PATH]"
let arguments = Array(CommandLine.arguments.dropFirst())
let files = FileManager.default
let home = files.homeDirectoryForCurrentUser

func fail(_ message: String, status: Int32 = 1) -> Never {
    fputs("rice-menu: \(message)\n", stderr)
    exit(status)
}

let config: URL
switch arguments.count {
case 0:
    config = home.appendingPathComponent(".config/rice-menu/menu.json")
case 1 where arguments[0] == "--help" || arguments[0] == "-h":
    print(usage)
    exit(0)
case 2 where arguments[0] == "--config":
    config = URL(fileURLWithPath: arguments[1])
default:
    fail(usage, status: 2)
}

let lock = open(files.temporaryDirectory.appendingPathComponent("rice-menu.lock").path,
                O_CREAT | O_RDWR | O_CLOEXEC | O_NOFOLLOW, S_IRUSR | S_IWUSR)
guard lock >= 0 else { perror("rice-menu lock"); exit(1) }
if flock(lock, LOCK_EX | LOCK_NB) != 0 {
    if errno == EWOULDBLOCK { exit(0) }
    perror("rice-menu lock")
    exit(1)
}

let commands: [Node]
do {
    commands = try commandNodes(from: Data(contentsOf: config))
} catch let error as CocoaError where error.code == .fileReadNoSuchFile && arguments.isEmpty {
    commands = []
} catch {
    fail("\(config.path): \(error.localizedDescription)")
}

let apps = appNodes(in: [URL(fileURLWithPath: "/Applications"), URL(fileURLWithPath: "/System/Applications"),
                         home.appendingPathComponent("Applications")])
let app = NSApplication.shared
app.setActivationPolicy(.accessory)
guard let screen = NSScreen.screens.first(where: { $0.frame.contains(NSEvent.mouseLocation) }) ?? NSScreen.main
else { fail("no display available") }

let menu = Menu(nodes: apps + commands) { action in
    switch action {
    case .app(let url):
        guard NSWorkspace.shared.open(url) else { fail("could not open \(url.path)") }
    case .command(let executable, let arguments):
        let process = Process()
        process.executableURL = URL(fileURLWithPath: executable)
        process.arguments = arguments
        process.currentDirectoryURL = home
        do { try process.run() } catch { fail("could not start \(executable): \(error.localizedDescription)") }
    case nil:
        break
    }
    app.terminate(nil)
}
showMenu(menu, on: screen)
