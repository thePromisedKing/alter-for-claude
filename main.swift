// Alter: pick a Claude account, open Claude Desktop signed in to it.
// Standalone: needs only Claude Desktop. Each account is a separate Claude data
// folder, opened with `open -n -a Claude --args --user-data-dir=<folder>`.
// Accounts made by claude-multiprofile (if present) are listed and opened
// through their own launchers; this app never edits or removes them.
import AppKit
import SwiftUI

let fm = FileManager.default
let home = ProcessInfo.processInfo.environment["HOME"] ?? NSHomeDirectory()
let appSupport = home + "/Library/Application Support"
let storeDir = appSupport + "/Alter"
let storePath = storeDir + "/accounts.json"
let legacyRegistry = home + "/.config/claude-multiprofile/profiles.json"
let colors = ["orange", "red", "yellow", "green", "teal", "blue", "purple", "pink"]
// Names whose folders collide with Claude's own or other tools' folders.
let reserved: Set = ["default", "3p", "mem", "code", "desktop", "profiles", "multiprofile"]

struct Failure: LocalizedError { let errorDescription: String? }
func fail(_ msg: String) -> Failure { Failure(errorDescription: msg) }

struct Account: Codable, Identifiable {
    var name: String
    var color: String?
    var dataDir: String?   // nil = the default account
    var codeDir: String?   // Claude Code config for sessions started inside this Desktop
    var launcher: String?  // set for claude-multiprofile accounts
    var id: String { name }
}

struct LegacyRegistry: Decodable {
    struct Profile: Decodable { let name: String; let desktop: Desktop? }
    struct Desktop: Decodable { let appPath: String; let dataDir: String; let color: String? }
    let profiles: [Profile]
}

func ownAccounts() -> [Account] {
    guard let data = fm.contents(atPath: storePath) else { return [] }
    return (try? JSONDecoder().decode([Account].self, from: data)) ?? []
}

func saveOwn(_ accounts: [Account]) throws {
    try fm.createDirectory(atPath: storeDir, withIntermediateDirectories: true)
    let enc = JSONEncoder()
    enc.outputFormatting = [.prettyPrinted, .sortedKeys]
    try enc.encode(accounts).write(to: URL(fileURLWithPath: storePath), options: .atomic)
}

func loadAccounts() -> [Account] {
    var list = [Account(name: "default")]
    if let data = fm.contents(atPath: legacyRegistry),
       let reg = try? JSONDecoder().decode(LegacyRegistry.self, from: data) {
        list += reg.profiles.compactMap { p in
            p.desktop.map { Account(name: p.name, color: $0.color, dataDir: $0.dataDir, launcher: $0.appPath) }
        }
    }
    return list + ownAccounts()
}

func claudeApp() -> URL? {
    NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.anthropic.claudefordesktop")
}

// Main Claude processes now running, keyed by data folder (nil = default account).
func runningInstances() -> [String?: pid_t] {
    let p = Process()
    p.executableURL = URL(fileURLWithPath: "/bin/ps")
    p.arguments = ["-axww", "-o", "pid=,args="]
    let pipe = Pipe()
    p.standardOutput = pipe
    guard (try? p.run()) != nil else { return [:] }
    let out = String(decoding: pipe.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
    p.waitUntilExit()
    let flag = " --user-data-dir="
    var found: [String?: pid_t] = [:]
    for line in out.split(separator: "\n") {
        guard let r = line.range(of: ".app/Contents/MacOS/Claude") else { continue }
        let rest = line[r.upperBound...]
        let dir: String?
        if rest.isEmpty { dir = nil }
        else if rest.hasPrefix(flag) { dir = rest.dropFirst(flag.count).components(separatedBy: " --")[0] }
        else { continue }  // a helper process, or flags we don't recognise
        if let pid = pid_t(line.split(separator: " ")[0]) { found[dir] = pid }
    }
    return found
}

func runningPid(dataDir: String?) -> pid_t? { runningInstances()[dataDir] }

func open(_ a: Account) throws {
    if let launcher = a.launcher {
        guard fm.fileExists(atPath: launcher) else { throw fail("Launcher missing: \(launcher)") }
        NSWorkspace.shared.open(URL(fileURLWithPath: launcher))
        return
    }
    if let pid = runningPid(dataDir: a.dataDir), let app = NSRunningApplication(processIdentifier: pid) {
        app.activate(options: [.activateAllWindows])
        return
    }
    guard let claude = claudeApp() else { throw fail("Claude Desktop is not installed. Get it from claude.ai/download.") }
    var args = ["-n", "-a", claude.path]
    if let c = a.codeDir { args += ["--env", "CLAUDE_CONFIG_DIR=\(c)"] }
    if let d = a.dataDir { args += ["--args", "--user-data-dir=\(d)"] }
    let p = Process()
    p.executableURL = URL(fileURLWithPath: "/usr/bin/open")
    p.arguments = args
    try p.run()
}

// Claude reads per-data-folder policy from <dataDir>-3p/configLibrary. Without
// this, a non-default copy updates itself and relaunches on the default account.
func blockUpdates(configRoot: String) throws {
    let lib = configRoot + "/configLibrary"
    try fm.createDirectory(atPath: lib, withIntermediateDirectories: true)
    let id = UUID().uuidString.lowercased()
    try #"{"disableAutoUpdates": true}"#.write(toFile: "\(lib)/\(id).json", atomically: true, encoding: .utf8)
    try #"{"appliedId":"\#(id)","entries":[{"id":"\#(id)","name":"Default"}]}"#
        .write(toFile: "\(lib)/_meta.json", atomically: true, encoding: .utf8)
    try #"{"writtenBy":"Alter","why":"stops this account's Claude from self-updating onto the default account"}"#
        .write(toFile: "\(configRoot)/.claude-accounts", atomically: true, encoding: .utf8)
}

func createAccount(name raw: String, color: String) throws {
    let name = raw.trimmingCharacters(in: .whitespaces).lowercased()
    guard name.range(of: "^[a-z0-9][a-z0-9-]*$", options: .regularExpression) != nil else {
        throw fail("Use lowercase letters, numbers and hyphens only.")
    }
    guard !reserved.contains(name) else { throw fail("\"\(name)\" is reserved. Pick another name.") }
    guard !name.hasPrefix("claude") else { throw fail("Leave out \"claude\"; it is added for you.") }
    guard !loadAccounts().contains(where: { $0.name == name }) else { throw fail("An account named \"\(name)\" already exists.") }

    let dataDir = "\(appSupport)/Claude-\(name.capitalized)"
    let codeDir = "\(home)/.claude-\(name)"
    let configRoot = dataDir + "-3p"
    for p in [dataDir, codeDir, configRoot] where fm.fileExists(atPath: p) {
        throw fail("\(p) already exists. Left untouched; pick another name.")
    }
    try fm.createDirectory(atPath: dataDir, withIntermediateDirectories: false)
    try fm.createDirectory(atPath: codeDir, withIntermediateDirectories: false)
    try blockUpdates(configRoot: configRoot)
    try saveOwn(ownAccounts() + [Account(name: name, color: color.isEmpty ? nil : color, dataDir: dataDir, codeDir: codeDir)])
}

func showError(_ error: Error) {
    let alert = NSAlert()
    alert.messageText = error.localizedDescription
    alert.runModal()
}

// MARK: - Look

func hex(_ v: UInt32) -> Color {
    Color(.sRGB, red: Double(v >> 16 & 255) / 255, green: Double(v >> 8 & 255) / 255, blue: Double(v & 255) / 255)
}

// Top and bottom of each account color's gradient.
func palette(_ name: String?) -> [Color] {
    switch name {
    case "orange": [hex(0xFFA756), hex(0xF06A2B)]
    case "red": [hex(0xFF7A7A), hex(0xE5484D)]
    case "yellow": [hex(0xFFD666), hex(0xF2A93B)]
    case "green": [hex(0x6EE7A0), hex(0x22A861)]
    case "teal": [hex(0x4FE3D0), hex(0x1E9BB5)]
    case "blue": [hex(0x6FB1FF), hex(0x3A6FF0)]
    case "purple": [hex(0xB794FF), hex(0x7C4DDB)]
    case "pink": [hex(0xFF8FC7), hex(0xE0479E)]
    default: [hex(0x9AA3B5), hex(0x5E687C)]
    }
}

struct Avatar: View {
    let name: String
    let color: String?
    var size: CGFloat = 44

    var body: some View {
        Circle()
            .fill(LinearGradient(colors: palette(color), startPoint: .top, endPoint: .bottom))
            .overlay(
                Text(name.isEmpty ? "?" : name.prefix(1).uppercased())
                    .font(.system(size: size * 0.44, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
            )
            .frame(width: size, height: size)
            .shadow(color: palette(color)[1].opacity(0.35), radius: 6, y: 3)
    }
}

struct Card<Content: View>: View {
    @ViewBuilder let content: Content
    @State private var hover = false

    var body: some View {
        content
            .padding(14)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(Color(nsColor: .controlBackgroundColor))
                    .shadow(color: .black.opacity(hover ? 0.14 : 0.06), radius: hover ? 10 : 4, y: hover ? 4 : 2)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(Color(nsColor: .separatorColor).opacity(0.6))
            )
            .scaleEffect(hover ? 1.01 : 1)
            .animation(.easeOut(duration: 0.15), value: hover)
            .onHover { hover = $0 }
    }
}

// MARK: - Main window

struct ContentView: View {
    @State private var accounts = loadAccounts()
    @State private var running: [String?: pid_t] = runningInstances()
    @State private var adding = false
    private let tick = Timer.publish(every: 3, on: .main, in: .common).autoconnect()

    func refresh() {
        accounts = loadAccounts()
        running = runningInstances()
    }

    func isRunning(_ a: Account) -> Bool { running[a.dataDir] != nil }

    func launch(_ a: Account) {
        do { try open(a) } catch { showError(error) }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { refresh() }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 14) {
                Image(nsImage: NSApp.applicationIconImage)
                    .resizable()
                    .frame(width: 52, height: 52)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Alter").font(.system(size: 22, weight: .bold, design: .rounded))
                    let on = accounts.filter(isRunning).count
                    Text("\(accounts.count) accounts · \(on) running")
                        .font(.subheadline).foregroundStyle(.secondary)
                }
                Spacer()
            }
            .padding(.horizontal, 24)
            .padding(.top, 34)
            .padding(.bottom, 18)

            ScrollView {
                VStack(spacing: 10) {
                    ForEach(accounts) { a in
                        Card {
                            HStack(spacing: 14) {
                                Avatar(name: a.name, color: a.color)
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(a.name.capitalized).font(.system(size: 15, weight: .semibold))
                                    HStack(spacing: 6) {
                                        Circle()
                                            .fill(isRunning(a) ? Color.green : Color.secondary.opacity(0.4))
                                            .frame(width: 7, height: 7)
                                        Text(isRunning(a) ? "Running" : "Not running")
                                            .font(.caption).foregroundStyle(.secondary)
                                    }
                                }
                                Spacer()
                                Button(isRunning(a) ? "Switch to" : "Open") { launch(a) }
                                    .buttonStyle(.borderedProminent)
                                    .tint(palette(a.color)[1])
                                    .controlSize(.large)
                            }
                        }
                        .contentShape(Rectangle())
                        .onTapGesture(count: 2) { launch(a) }
                    }

                    Button { adding = true } label: {
                        HStack(spacing: 10) {
                            Image(systemName: "plus.circle.fill").font(.title2)
                            Text("Add account").font(.system(size: 14, weight: .medium))
                        }
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 18)
                        .background(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .strokeBorder(style: StrokeStyle(lineWidth: 1.5, dash: [6, 4]))
                                .foregroundStyle(Color.secondary.opacity(0.5))
                        )
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 20)
            }
        }
        .frame(minWidth: 420, minHeight: 380)
        .background(
            LinearGradient(colors: [hex(0x5B5BD6).opacity(0.10), .clear], startPoint: .top, endPoint: .center)
                .ignoresSafeArea()
        )
        .sheet(isPresented: $adding, onDismiss: refresh) { AddView() }
        .onReceive(tick) { _ in running = runningInstances() }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in refresh() }
    }
}

// MARK: - Add account

struct AddView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var color = "blue"
    @State private var error = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(spacing: 14) {
                Avatar(name: name, color: color, size: 56)
                    .animation(.easeOut(duration: 0.2), value: color)
                VStack(alignment: .leading, spacing: 2) {
                    Text("New account").font(.system(size: 18, weight: .bold, design: .rounded))
                    Text(name.isEmpty ? "Choose a name and a color" : name.lowercased())
                        .font(.subheadline).foregroundStyle(.secondary)
                }
            }

            VStack(alignment: .leading, spacing: 6) {
                Text("Name").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                TextField("work, personal, client-acme", text: $name)
                    .textFieldStyle(.roundedBorder)
                    .controlSize(.large)
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("Color").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                HStack(spacing: 10) {
                    ForEach(colors, id: \.self) { c in
                        Button { color = c } label: {
                            Circle()
                                .fill(LinearGradient(colors: palette(c), startPoint: .top, endPoint: .bottom))
                                .frame(width: 28, height: 28)
                                .overlay(
                                    Image(systemName: "checkmark")
                                        .font(.system(size: 12, weight: .bold))
                                        .foregroundStyle(.white)
                                        .opacity(color == c ? 1 : 0)
                                )
                                .overlay(Circle().strokeBorder(Color.primary.opacity(color == c ? 0.5 : 0), lineWidth: 2).padding(-4))
                        }
                        .buttonStyle(.plain)
                        .help(c.capitalized)
                        .accessibilityLabel(c.capitalized)
                        .accessibilityAddTraits(color == c ? .isSelected : [])
                    }
                }
            }

            Label("Starts empty; you sign in when it opens. Existing accounts and folders are never changed or removed.",
                  systemImage: "lock.shield")
                .font(.caption).foregroundStyle(.secondary)

            if !error.isEmpty {
                Label(error, systemImage: "exclamationmark.triangle.fill")
                    .font(.callout).foregroundStyle(.red)
            }

            HStack {
                Spacer()
                Button("Cancel") { dismiss() }
                    .keyboardShortcut(.cancelAction)
                    .controlSize(.large)
                Button("Create account") {
                    do { try createAccount(name: name, color: color); dismiss() }
                    catch { self.error = error.localizedDescription }
                }
                .keyboardShortcut(.defaultAction)
                .buttonStyle(.borderedProminent)
                .tint(palette(color)[1])
                .controlSize(.large)
                .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
        .padding(24)
        .frame(width: 440)
    }
}

#if !SELFTEST
@main
struct AlterApp: App {
    var body: some Scene {
        WindowGroup("Alter") { ContentView() }
            .windowStyle(.hiddenTitleBar)
            .defaultSize(width: 460, height: 540)
    }
}
#endif
