import Foundation

// 1.37: after Booth Check opens Stream Deck (in the background), Stream Deck still took the front and
// macOS left full-screen Lightkey for the desktop (church Mac, 1 Dec 2026). Lightkey goes back in front,
// but only if it was in front before, and only away from Stream Deck, the Finder or nothing.
var failures = 0
func expect(_ name: String, _ ok: Bool) {
    print((ok ? "PASS  " : "FAIL  ") + name)
    if !ok { failures += 1 }
}

let lk = IDs.lightkey, sd = IDs.streamDeck
expect("Lightkey was in front, Stream Deck now: put it back", shouldRefrontLightkeyAfterDeck(wasFront: lk, nowFront: sd))
expect("Lightkey was in front, the desktop (Finder) now: put it back", shouldRefrontLightkeyAfterDeck(wasFront: lk, nowFront: "com.apple.finder"))
expect("Lightkey was in front, nothing now: put it back", shouldRefrontLightkeyAfterDeck(wasFront: lk, nowFront: nil))
expect("Lightkey still in front: nothing to do", !shouldRefrontLightkeyAfterDeck(wasFront: lk, nowFront: lk))
expect("A person went to ProPresenter: leave it", !shouldRefrontLightkeyAfterDeck(wasFront: lk, nowFront: "com.renewedvision.propresenter"))
expect("macOS's password box: leave it", !shouldRefrontLightkeyAfterDeck(wasFront: lk, nowFront: "com.apple.SecurityAgent"))
expect("Booth Check's own window: leave it", !shouldRefrontLightkeyAfterDeck(wasFront: lk, nowFront: Bundle.main.bundleIdentifier ?? "app.boothcheck.BoothCheck"))
expect("Lightkey wasn't in front before: leave it", !shouldRefrontLightkeyAfterDeck(wasFront: "com.apple.finder", nowFront: sd))
expect("Nothing was in front before: leave it", !shouldRefrontLightkeyAfterDeck(wasFront: nil, nowFront: sd))

if failures > 0 { print("\(failures) failed"); exit(1) }
