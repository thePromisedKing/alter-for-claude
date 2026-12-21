// Self-check, run with ./selftest.sh. Never writes to your real home folder:
// creation is tested under a throwaway HOME.
import Foundation

func refused(_ name: String) -> Bool { (try? createAccount(name: name, color: "")) == nil }

@main
struct SelfTest {
    static func main() {
        if ProcessInfo.processInfo.environment["SELFTEST_CREATE"] == nil {
            // Real home, read-only checks.
            for n in ["Bad Name", "3p", "claude-x", "default", "", "-x"] { assert(refused(n), "should refuse \(n)") }
            for a in loadAccounts().dropFirst() {
                assert(refused(a.name), "should refuse existing \(a.name)")
            }
            if fm.fileExists(atPath: appSupport + "/Claude-Ramayana") { assert(refused("ramayana")) }
            assert(runningPid(dataDir: "/nonexistent") == nil)
            print("default running pid:", runningPid(dataDir: nil) as Any)
            for a in loadAccounts() where a.dataDir != nil {
                print("\(a.name) running pid:", runningPid(dataDir: a.dataDir) as Any)
            }
        } else {
            // Throwaway HOME: create, then the same name must be refused.
            try! createAccount(name: "work", color: "blue")
            let a = ownAccounts()
            assert(a.count == 1 && a[0].color == "blue")
            assert(fm.fileExists(atPath: a[0].dataDir!) && fm.fileExists(atPath: a[0].codeDir!))
            assert(fm.fileExists(atPath: a[0].dataDir! + "-3p/configLibrary/_meta.json"))
            assert(refused("work"))
            print("created:", a[0].dataDir!)
        }
        print("OK")
    }
}
