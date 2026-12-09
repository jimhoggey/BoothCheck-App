import Foundation

// 1.39: Stream Deck 7's own "Start Stream Deck at login" isn't a login item (it registers the
// com.elgato.StreamDeck.trampoline agent), so the deckLogin row never saw it and Stream Deck started
// during the replug card (church Mac, Dec 2026). The row now reads that agent with launchctl print.
var failures = 0
func expect(_ name: String, _ ok: Bool) {
    print((ok ? "PASS  " : "FAIL  ") + name)
    if !ok { failures += 1 }
}

// launchctl print output, as on the dev Mac (Stream Deck 7.6, setting on) and for a missing service.
let registered = "gui/501/com.elgato.StreamDeck.trampoline = {\n\tactive count = 1\n\tmanaged_by = com.apple.xpc.ServiceManagement\n\tstate = running\n"
let missing = "Bad request.\nCould not find service \"com.elgato.StreamDeck.trampoline\" in domain for user gui: 501\n"
expect("args read the user's gui domain", deckLoginAgentArgs(uid: 501) == ["print", "gui/501/com.elgato.StreamDeck.trampoline"])
expect("registered agent: opens itself", deckOpensItselfFrom(launchctlOutput: registered, code: 0) == true)
expect("not found (113): doesn't", deckOpensItselfFrom(launchctlOutput: missing, code: 113) == false)
expect("not-found text with another code: doesn't", deckOpensItselfFrom(launchctlOutput: missing, code: 1) == false)
expect("some other error: can't tell", deckOpensItselfFrom(launchctlOutput: "launchctl: oops", code: 5) == nil)
expect("exit 0 without the label: can't tell", deckOpensItselfFrom(launchctlOutput: "", code: 0) == nil)

let item = LoginItem(name: "Elgato Stream Deck", path: "/Applications/Elgato Stream Deck.app")

// Start-up on: Stream Deck must not open itself either way.
let own = deckLoginCheck(autoStart: true, loginItem: nil, opensItself: true)
expect("start-up, own setting on: warn", own.status == .warn)
expect("start-up, own setting on: says where to untick", own.fix?.contains("Start Stream Deck at login") == true)
if case .openApp(let id, _)? = own.action { expect("start-up, own setting on: opens Stream Deck", id == IDs.streamDeck) }
else { expect("start-up, own setting on: opens Stream Deck", false) }
let li = deckLoginCheck(autoStart: true, loginItem: item, opensItself: true)
if case .removeLoginItem? = li.action { expect("start-up, login item: removing it comes first (start-up repair)", li.status == .warn) }
else { expect("start-up, login item: removing it comes first (start-up repair)", false) }
expect("start-up, neither: ok", deckLoginCheck(autoStart: true, loginItem: nil, opensItself: false).status == .ok)
let unknown = deckLoginCheck(autoStart: true, loginItem: nil, opensItself: nil)
expect("start-up, couldn't read: ok, says so", unknown.status == .ok && unknown.detail.contains("Couldn\u{2019}t read"))
expect("same row id either way", own.id == "deckLogin" && li.id == "deckLogin")

// Start-up off: either way of opening at login is fine.
expect("no start-up, own setting on: ok", deckLoginCheck(autoStart: false, loginItem: nil, opensItself: true).status == .ok)
expect("no start-up, login item: ok", deckLoginCheck(autoStart: false, loginItem: item, opensItself: false).status == .ok)
let none = deckLoginCheck(autoStart: false, loginItem: nil, opensItself: false)
if case .addStreamDeckToLogin? = none.action { expect("no start-up, neither: warn, add it", none.status == .warn) }
else { expect("no start-up, neither: warn, add it", false) }
expect("incident shows both reads", passTitlesForCheck("deckLogin") == ["What opens at login", "Stream Deck's own Start at login"])

print(failures == 0 ? "All passed" : "\(failures) failed")
exit(failures == 0 ? 0 : 1)
