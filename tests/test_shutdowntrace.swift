import Foundation
import CoreGraphics

// 1.35: diagnostics only. The shutdown trace (why Lightkey was made to quit on 29 Nov 2026, and what
// olad and the DMX box did meanwhile), the start-up's dmx_wait timeline, and the session's DMX flaps.
// Run with tests/run.sh, which compiles this next to a copy of BoothCheck.swift (no @main).
var failures = 0
func expect(_ name: String, _ ok: Bool, _ got: @autoclosure () -> String = "") {
    print((ok ? "PASS  " : "FAIL  ") + name + (ok ? "" : "   (got: \(got()))"))
    if !ok { failures += 1 }
}

// 1. ps samples: pid, parent, CPU, state, age; a decimal comma reads as a point; junk lines skipped.
let ps = parsePsSamples("  812     1  35.2 R      01:02:03\n 815   812   4,1 S    00:35\nps: no such process\n")
expect("ps: two processes", ps.count == 2, "\(ps)")
expect("ps: Lightkey's CPU and state", ps[812] == ProcSample(pid: 812, ppid: 1, cpu: 35.2, stat: "R", etime: "01:02:03"), "\(String(describing: ps[812]))")
expect("ps: olad's decimal comma", ps[815]?.cpu == 4.1 && ps[815]?.ppid == 812, "\(String(describing: ps[815]))")
expect("ps: nothing printed, nothing parsed", parsePsSamples("").isEmpty)

// 2. Questions: the quit question uses the Quit press's own test; save questions are told apart.
let quitQ = traceQuestion(texts: ["Are you sure you want to quit Lightkey?"], buttons: ["Cancel", "Quit"],
                          message: "Are you sure you want to quit Lightkey?", quit: "Quit")
expect("the quit question is the quit question", quitQ.isQuit && !quitQ.isSave)
let saveQ = traceQuestion(texts: ["Do you want to save the changes made to the document?"], buttons: ["Save", "Cancel", "Don\u{2019}t Save"],
                          message: "Are you sure you want to quit Lightkey?", quit: "Quit")
expect("a save sheet is about saving, not the quit question", saveQ.isSave && !saveQ.isQuit)
expect("Don't Save alone counts as saving", isSaveQuestion(texts: [], buttons: ["Don't Save"]))
expect("an Authenticate alert isn't about saving", !isSaveQuestion(texts: ["Lightkey needs your password"], buttons: ["Authenticate", "Cancel"]))
expect("question text", quitQ.text == "\u{201C}Are you sure you want to quit Lightkey?\u{201D} [Cancel | Quit]", quitQ.text)

// 3. Why Quit wasn't pressed.
var d = ShutdownTraceData()
d.trigger = "power_off"
expect("Lightkey not open", whyNotPressed(d) == "not_open")
d.lightkeyOpen = true
d.lightkeyPID = 812
expect("closed by itself (not forced, nothing pressed)", whyNotPressed(d) == "closed_by_itself", whyNotPressed(d))
d.pressedAt = 1.2
expect("pressed", whyNotPressed(d) == "pressed")
d.pressedAt = nil
d.forcedAt = 15.0
d.looks = [TraceLook(at: 0, label: "the quit request", front: false), TraceLook(at: 1, label: "1 s", front: false)]
expect("forced, never in front, nothing asked: not_front_no_alert", whyNotPressed(d) == "not_front_no_alert", whyNotPressed(d))
d.looks[1].front = true
expect("forced, in front, nothing asked: front_no_alert", whyNotPressed(d) == "front_no_alert", whyNotPressed(d))
d.looks[1].questions = [saveQ]
expect("forced with a save sheet up: save_sheet", whyNotPressed(d) == "save_sheet", whyNotPressed(d))
d.looks[1].questions = [quitQ]
expect("forced although the quit question was seen: seen_not_pressed", whyNotPressed(d) == "seen_not_pressed", whyNotPressed(d))
d.looks[1].questions = []
d.looks = d.looks.map { var l = $0; l.ax = "cannotComplete"; return l }
expect("Accessibility never answered: ax_unreadable", whyNotPressed(d) == "ax_unreadable", whyNotPressed(d))

// 4. olad outliving Lightkey.
var o = ShutdownTraceData()
o.quitAt = 8
o.lightkeyExitAt = 15.6
expect("no olad: -1", oladLingered(o) == -1)
o.oladPID = 815
o.oladExitAt = 16.1
expect("olad went 0.5 s after Lightkey", oladLingered(o) == 0.5, "\(oladLingered(o))")
o.oladExitAt = 15.0
expect("olad went first: 0", oladLingered(o) == 0)
o.oladExitAt = nil
o.endAt = 8 + 20
expect("olad still running at the end: lingered until then", oladLingered(o) == 4.4, "\(oladLingered(o))")

// 5. A whole trace, as Sunday 29 Nov might have looked: Blackout on, Lightkey full screen but not in
//    front, nothing asked, made to quit at 15 s, olad orphaned and still running at the end.
var t = ShutdownTraceData()
t.trigger = "power_off"
t.countdown = 60
t.accessibility = true
t.lightkeyOpen = true
t.lightkeyPID = 812
t.oladPID = 815
t.quitAt = 7.4
t.forcedAt = 15.0
t.lightkeyExitAt = 15.6
t.oladOrphanAt = 15.6
t.lightkeyCPUMax = 38.5
t.oladCPUMax = 6.2
t.dmxAtStart = true
t.dmxAtEnd = true
t.midiListening = true
t.midiBlackout = 1
t.midiClose = 0
t.blackout = "deck_file"
t.blackoutNote = "MIDI channel 2, note 0"
t.blackoutSends = 1
t.blackoutReplyMs = 8
t.endAt = 23.5
t.lines = [.init(at: 0, text: "quit the other apps: No other apps were open."),
           .init(at: 0.1, text: "black out the stage: Send 1: Sent note-on, MIDI channel 2, note 0, velocity 127 (bytes 91 00 7F) to \u{201C}Lightkey Input\u{201D}. The note is the show\u{2019}s .deck.json."),
           .init(at: 0.1, text: "Lightkey Output: 91 00 7F (on), 8 ms after the send"),
           .init(at: 7.4, text: "Lightkey (pid 812) asked to quit"),
           .init(at: 22.4, text: "Lightkey made to quit (force)")]
var look0 = TraceLook(at: 0, label: "the quit request")
look0.windows = 1
look0.onScreen = 3
look0.windowList = [cgWindowText([kCGWindowLayer as String: 0, kCGWindowIsOnscreen as String: true,
                                  kCGWindowBounds as String: ["X": 0, "Y": 0, "Width": 1512, "Height": 982], kCGWindowName as String: "BackupChurch_modular_v36"])]
look0.axMs = 14
look0.axWindows = ["\u{201C}BackupChurch_modular_v36\u{201D} AXStandardWindow full screen"]
look0.fullScreen = true
var look14 = look0
look14.at = 14.8
look14.label = "just before the force-quit"
t.looks = [look0, look14]
t.cpu = ["0.0  lightkey 38.5 S  olad 6.2 S", "0.5  lightkey 12.0 S  olad 5.9 S"]
t.olaTail = "plugins/ftdidmx/FtdiDmxPlugin.cpp:120: Found 1 FTDI devices with PID: 24577."
t.usbChanges = []

let props = shutdownTraceProps(t)
expect("props: at most 21 (25 with seq, launch, and at/late_h when sent late)", props.count <= 21, "\(props.count)")
expect("props: why_not_pressed", props["why_not_pressed"] == .string("not_front_no_alert"), "\(String(describing: props["why_not_pressed"]))")
expect("props: front and full screen at the quit request", props["lk_front_at_quit"] == .int(0) && props["lk_fullscreen"] == .int(1))
expect("props: no quit alert, no save sheet", props["quit_alert_seen"] == .int(0) && props["save_sheet_seen"] == .int(0))
expect("props: windows", props["lightkey_windows_max"] == .int(1) && props["lightkey_onscreen_max"] == .int(3))
expect("props: Lightkey exit and CPU", props["lk_exit_s"] == .double(15.6) && props["lk_cpu_max"] == .double(38.5))
expect("props: olad still running at the end, 0.5 s after Lightkey", props["olad_exit_s"] == .double(-1) && props["olad_lingered_s"] == .double(0.5),
       "\(String(describing: props["olad_lingered_s"]))")
expect("props: olad orphaned", props["olad_orphaned"] == .int(1))
expect("props: Lightkey Output counts", props["midi_out_blackout"] == .int(1) && props["midi_out_during_close"] == .int(0))
expect("props: Blackout source and reply", props["bo_source"] == .string("deck_file") && props["bo_reply_ms"] == .int(8))
expect("props: DMX box on USB throughout", props["dmx"] == .string("on>on"), "\(String(describing: props["dmx"]))")
var gone = t
gone.dmxAtEnd = false
gone.usbChanges = [FTDIWatch.Change(at: 16, present: false)]
expect("props: DMX box left USB during the close", shutdownTraceProps(gone)["dmx"] == .string("on>off 1 change"))
expect("props: no IOKit watch", shutdownTraceProps(ShutdownTraceData())["dmx"] == .string("unwatched"))
expect("props: ax ok", props["ax"] == .string("ok"), "\(String(describing: props["ax"]))")
expect("props: every string fits a prop", props.values.allSatisfy { if case .string(let s) = $0 { return s.utf16.count <= 170 }; return true })

let text = shutdownTraceText(t)
print("---- example trace text ----\n" + text + "---- end ----")
expect("text: header", text.hasPrefix("Booth Check shutdown trace: trigger power_off, countdown 60.0 s."))
expect("text: the Blackout's reply", text.contains("first reply 8 ms after a send"))
expect("text: the force-quit on the timeline", text.contains("+22.4 s  Lightkey made to quit (force)"))
expect("text: the look before the force-quit", text.contains("14.8 s (just before the force-quit): not front, full screen"))
expect("text: window server entry", text.contains("layer 0 on screen 1512x982 \u{201C}BackupChurch_modular_v36\u{201D}"))
expect("text: OLA log tail", text.contains("Found 1 FTDI devices with PID: 24577."))
expect("text: summary line", text.contains("why_not_pressed=not_front_no_alert"))
// It goes as the `shutdown` incident: log_chunk pieces join back to the same text.
let chunks = logChunkProps(text, incident: "shutdown")
expect("text: log_chunk round trip", joinLogChunks(chunks) == text && chunks.count <= 2, "\(chunks.count) parts")

// 6. The Accessibility errors the trace names.
expect("cannotComplete", axErrorName(.cannotComplete) == "cannotComplete")
expect("apiDisabled", axErrorName(.apiDisabled) == "apiDisabled")

// 7. dmx_wait: found after the replug card, the box flickering first.
let start: TimeInterval = 1000
let flicker = [FTDIWatch.Change(at: 1012.3, present: true), FTDIWatch.Change(at: 1014.1, present: false),
               FTDIWatch.Change(at: 1020.54, present: true)]
expect("timeline", usbTimelineText(flicker, from: start) == "12.3 on, 14.1 off, 20.5 on", usbTimelineText(flicker, from: start))
let many = (0..<60).map { FTDIWatch.Change(at: start + Double($0), present: $0 % 2 == 0) }
let long = usbTimelineText(many, from: start)
expect("a long timeline keeps the newest and fits a prop", long.utf16.count <= 160 && long.hasPrefix("\u{2026} ") && long.hasSuffix("59.0 off"), long)
let w = dmxWaitProps(found: true, firstTry: false, waited: 21.04, card: true, planes: DMXPlanes(usbPlane: true, servicePlane: true),
                     changes: flicker, start: start, watching: true)
expect("dmx_wait found after the card", w["result"] == .string("found") && w["first_try"] == .int(0) && w["card"] == .int(1))
expect("dmx_wait counts", w["appeared"] == .int(2) && w["vanished"] == .int(1) && w["wait_s"] == .double(21.0) && w["planes"] == .string("both"))
let w2 = dmxWaitProps(found: true, firstTry: true, waited: 0.3, card: false, planes: DMXPlanes(usbPlane: false, servicePlane: true),
                      changes: [], start: start, watching: false)
expect("dmx_wait first try, no IOKit watch: no counts", w2["first_try"] == .int(1) && w2["appeared"] == nil && w2["planes"] == .string("ioservice"))
let w3 = dmxWaitProps(found: false, firstTry: false, waited: 300, card: true, planes: DMXPlanes(), changes: [], start: start, watching: true)
expect("dmx_wait skipped", w3["result"] == .string("skipped") && w3["planes"] == .string("none") && w3["timeline"] == .string(""))

// 8. The session's DMX flaps go on session_summary; an older session.json without them still loads.
var tally = SessionTally(session: "s", version: "1.35", launch: "by_hand", startedWall: 0)
tallyDMXChange(&tally, present: false)
tallyDMXChange(&tally, present: true)
tallyDMXChange(&tally, present: false)
let sum = sessionSummaryProps(tally, at: 100, ended: "quit")
expect("session_summary dmx_flaps 2, dmx_appeared 1", sum["dmx_flaps"] == .int(2) && sum["dmx_appeared"] == .int(1), "\(String(describing: sum["dmx_flaps"]))")
expect("no changes: zeros", sessionSummaryProps(SessionTally(session: "s", version: "1", launch: "x", startedWall: 0), at: 1, ended: "quit")["dmx_flaps"] == .int(0))
let old = #"{"session":"s","version":"1.34","launch":"by_hand","startedWall":0,"elapsed":5,"savedWall":0,"passes":1,"startups":0,"people":0,"rows":{},"sent":false}"#
expect("1.34's session.json still loads", (try? JSONDecoder().decode(SessionTally.self, from: Data(old.utf8)))?.dmxFlaps == nil
       && (try? JSONDecoder().decode(SessionTally.self, from: Data(old.utf8))) != nil)

// 9. Small helpers.
expect("lastLines", lastLines("a\nb\nc\nd", 2) == "c\nd")
expect("lastLines, fewer lines than asked", lastLines("a\nb", 40) == "a\nb")
expect("a window with no name", cgWindowText([kCGWindowLayer as String: 25, kCGWindowIsOnscreen as String: false]) == "layer 25 off screen 0x0 (no name)",
       cgWindowText([kCGWindowLayer as String: 25]))

if failures > 0 { print("\(failures) FAILED"); exit(1) }
print("All shutdown trace tests pass")
