import Foundation

// 1.38: the replug card fills most of the screen with huge words (the owner, 9 Dec 2026).
var failures = 0
func expect(_ name: String, _ ok: Bool) {
    print((ok ? "PASS  " : "FAIL  ") + name)
    if !ok { failures += 1 }
}

expect("first look: Unplug & replug", replugCardHeadline(.replug) == "Unplug & replug")
expect("from 90 s: Booth Check needs you", replugCardHeadline(.attention) == "Booth Check needs you")
expect("advice stage stays urgent", replugCardHeadline(.advice) == "Booth Check needs you")
expect("subhead names the blue DMX box", replugCardSubhead(.replug).contains("blue DMX box"))
expect("urgent subhead says what to do", replugCardSubhead(.attention).hasPrefix("Unplug & replug"))
let s = replugCardSize(screen: CGSize(width: 1920, height: 1080))
expect("card is most of a 1920x1080 screen", s.width == 1651 && s.height == 907)
let small = replugCardSize(screen: CGSize(width: 1280, height: 800))
expect("still most of a small screen", small.width > 1000 && small.height > 600)

if failures > 0 { print("\(failures) failed"); exit(1) }
