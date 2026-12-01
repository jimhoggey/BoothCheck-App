import Foundation

// 1.18: shutting the booth down, from the menu or at a set time each week.
// Run with tests/run.sh, which compiles this next to a copy of BoothCheck.swift (no @main).
var failures = 0
func expect(_ name: String, _ ok: Bool, _ got: @autoclosure () -> String = "") {
    print((ok ? "PASS  " : "FAIL  ") + name + (ok ? "" : "   (got: \(got()))"))
    if !ok { failures += 1 }
}

// Fixed dates: October 2026 in Sydney. The 10th is a Saturday, the 11th and 18th Sundays.
var cal = Calendar(identifier: .gregorian)
cal.timeZone = TimeZone(identifier: "Australia/Sydney")!
func date(_ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
    cal.date(from: DateComponents(year: 2026, month: 10, day: day, hour: hour, minute: minute))!
}
let onePM = 13 * 60

// 1. When the booth next shuts down by itself.
func next(_ now: Date, _ days: Set<Int>) -> Date? { nextShutdown(after: now, days: days, minute: onePM, calendar: cal) }
expect("Saturday noon, Sundays at 1 pm: tomorrow at 1 pm", next(date(10, 12), [1]) == date(11, 13), "\(String(describing: next(date(10, 12), [1])))")
expect("Sunday 12:59: today at 1 pm", next(date(11, 12, 59), [1]) == date(11, 13))
expect("Sunday 1 pm exactly: next week", next(date(11, 13), [1]) == date(18, 13))
expect("Monday, Sundays and Wednesdays: Wednesday", next(date(12, 9), [1, 4]) == date(14, 13))
expect("no days: never", next(date(12, 9), []) == nil)

// 2. Due only near the set time: a Mac that was off or asleep then mustn't shut down as it comes back.
let at = date(11, 13)
expect("before the time: not yet", shutdownDue(now: date(11, 12, 59), at: at) == .notYet)
expect("at the time: now", shutdownDue(now: at, at: at) == .now)
expect("ten minutes late (it was asleep): still now", shutdownDue(now: date(11, 13, 10), at: at) == .now)
expect("over half an hour late: missed, wait for the next", shutdownDue(now: date(11, 13, 31), at: at) == .missed)

// 3. Waiting for an app to close. 1.25: nothing waits for a person any more (church Mac, Oct 2026:
//    Lightkey asked "Are you sure you want to quit Lightkey?" and the Mac stayed on). Still open after
//    its time (Stream Deck 5 s, Lightkey 15 s) it's made to quit; if even that fails, the Mac stays on.
expect("closed: done", quitNext(running: false, waited: 1, forceAfter: 15) == .done)
expect("still closing: wait", quitNext(running: true, waited: 2, forceAfter: 15) == .wait)
expect("Lightkey still open at 10 s: wait (its Quit question gets answered)", quitNext(running: true, waited: 10, forceAfter: 15) == .wait)
expect("Lightkey still open after 15 s: make it quit", quitNext(running: true, waited: 16, forceAfter: 15) == .force)
expect("Stream Deck still open after 5 s: make it quit", quitNext(running: true, waited: 6, forceAfter: 5) == .force)
expect("made to quit and still there 15 s later: give up, the Mac stays on", quitNext(running: true, waited: 31, forceAfter: 15) == .giveUp)

// 3b. Which button to press: Quit on Lightkey's own "Are you sure you want to quit Lightkey?", and
//     nothing else, ever (not Save, Don't Save or Cancel, and nothing on any other question).
let sure = "Are you sure you want to quit Lightkey?"
expect("the quit question: press Quit",
       quitButton(texts: [sure], buttons: ["Quit", "Cancel"], message: sure, quit: "Quit") == 0)
expect("Quit second in the list: still Quit",
       quitButton(texts: ["", sure], buttons: ["Cancel", "Quit"], message: sure, quit: "Quit") == 1)
expect("a save question: press nothing",
       quitButton(texts: ["Do you want to save the changes made to the document?"], buttons: ["Save", "Cancel", "Don\u{2019}t Save"],
                  message: sure, quit: "Quit") == nil)
expect("the quit question with no Quit button: press nothing",
       quitButton(texts: [sure], buttons: ["OK", "Cancel"], message: sure, quit: "Quit") == nil)

// 4. Words on the sign and in This Mac.
expect("countdown 5:00", countdownText(300) == "5:00", countdownText(300))
expect("countdown 4:59", countdownText(299) == "4:59", countdownText(299))
expect("countdown 0:09", countdownText(9) == "0:09", countdownText(9))
expect("one day", shutdownDaysText([1]) == "Sundays", shutdownDaysText([1]))
expect("two days, in week order", shutdownDaysText([4, 1]) == "Sundays and Wednesdays", shutdownDaysText([4, 1]))
expect("three days", shutdownDaysText([1, 2, 3]) == "Sundays, Mondays and Tuesdays", shutdownDaysText([1, 2, 3]))
expect("every day", shutdownDaysText(Set(1...7)) == "every day", shutdownDaysText(Set(1...7)))

// 5. 1.20: shutting down when the power goes off (This Mac switch, off unless switched on).
func power(on: Bool = true, ac: Bool, outage: Bool, handled: Bool = false, busy: Bool = false) -> PowerNext {
    powerNext(enabled: on, onAC: ac, outage: outage, handled: handled, busy: busy)
}
expect("on the charger: power's back", power(ac: true, outage: false) == .powerBack)
expect("switch off: nothing, even when the power goes", power(on: false, ac: false, outage: true) == .nothing)
expect("started on battery, no power cut seen: nothing", power(ac: false, outage: false) == .nothing)
expect("the power went off while running: warn", power(ac: false, outage: true) == .warn)
expect("already warned this time: nothing", power(ac: false, outage: true, handled: true) == .nothing)
expect("a start-up or shutdown under way: not yet", power(ac: false, outage: true, busy: true) == .nothing)

expect("button: a 10-second warning", shutdownWarning(.button) == 10)
expect("set time: 5 minutes", shutdownWarning(.timed) == 300)
expect("power off: 30 seconds", shutdownWarning(.powerOff) == 30)
expect("power off: the sign says why, and how to stop it", shutdownWhy(.powerOff).contains("power") && shutdownWhy(.powerOff).contains("Plug"),
       shutdownWhy(.powerOff))
expect("set time: the sign says why", shutdownWhy(.timed).contains("set time"), shutdownWhy(.timed))

print(failures == 0 ? "ALL PASS" : "\(failures) FAILED")
exit(failures == 0 ? 0 : 1)
