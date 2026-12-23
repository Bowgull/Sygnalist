// Checks the shared core against made-up answers and a pretend Mac. `swift run corecheck`, or ./check.sh.
import Foundation
import SygnalistCore

var failed = 0, ran = 0
func check(_ ok: @autoclosure () -> Bool, _ what: String, line: Int = #line) {
    ran += 1
    if !ok() { failed += 1; print("FAIL line \(line): \(what)") }
}
func same<T: Equatable>(_ a: T, _ b: T, _ what: String, line: Int = #line) {
    ran += 1
    if a != b { failed += 1; print("FAIL line \(line): \(what)\n   got  \(a)\n   want \(b)") }
}

let fixtures = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    .deletingLastPathComponent().appendingPathComponent("Fixtures")
func fixture(_ name: String) -> Data { try! Data(contentsOf: fixtures.appendingPathComponent(name + ".json")) }

/// A fixture with some of it changed.
func edited(_ name: String, _ change: (inout [String: Any]) -> Void) -> Data {
    var o = try! JSONSerialization.jsonObject(with: fixture(name)) as! [String: Any]
    change(&o)
    return try! JSONSerialization.data(withJSONObject: o)
}
func state(_ data: Data) -> MacState? { try? MacState.read(data) }

setenv("TZ", "America/New_York", 1)            // the same days on every machine
NSTimeZone.resetSystemTimeZone()

decoding()
broken()
order()
groups()
calm()
ruledOut()
workLine()
questions()
agencies()
connections()
feed()
actingFeed()
reminders()
talking()
messages()
resumes()
trail()
words()
showsAtOnce()
await prep()
fourMore()
inboxCheck()
lockCheck()
chromeCheck()
scanKeyCheck()
glimpseCheck()
laterCheck()
refreshCheck()
await outbox()
await theLine()
print(failed == 0 ? "corecheck: \(ran) checks passed" : "corecheck: \(failed) of \(ran) FAILED")
exit(failed == 0 ? 0 : 1)
