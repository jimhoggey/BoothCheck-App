import Foundation

// 1.36: keeps running with the lid closed. The church MacBook runs clamshell; its pmset log showed
// "Entering Sleep state due to 'Clamshell Sleep' ... Using Batt" the moment the charger came out, so
// "Shut down when the power goes off" never showed its countdown. `pmset -a disablesleep 1` keeps it
// awake. Run with tests/run.sh, which compiles this next to a copy of BoothCheck.swift (no @main).
var failures = 0
func expect(_ name: String, _ ok: Bool, _ got: @autoclosure () -> String = "") {
    print((ok ? "PASS  " : "FAIL  ") + name + (ok ? "" : "   (got: \(got()))"))
    if !ok { failures += 1 }
}

// 1. Reading `pmset -g` (format from macOS 26: tabs after SleepDisabled, spaces elsewhere).
let plain = """
System-wide power settings:
Currently in use:
 standby              1
 sleep                1 (sleep prevented by powerd, bluetoothd)
 hibernatemode        3
 displaysleep         60
"""
let disabled = """
System-wide power settings:
 SleepDisabled\t\t1
Currently in use:
 standby              1
 sleep                0
"""
expect("SleepDisabled absent: sleep is on", !sleepDisabledFrom(pmsetOutput: plain))
expect("SleepDisabled 1: sleep is off", sleepDisabledFrom(pmsetOutput: disabled))
expect("SleepDisabled 0: sleep is on", !sleepDisabledFrom(pmsetOutput: disabled.replacingOccurrences(of: "\t\t1", with: "\t\t0")))
expect("spaces instead of tabs still read", sleepDisabledFrom(pmsetOutput: "System-wide power settings:\n SleepDisabled  1\n"))
expect("another key ending in SleepDisabled doesn't count", !sleepDisabledFrom(pmsetOutput: " NotSleepDisabled\t1\n"))
expect("nothing read: sleep is on", !sleepDisabledFrom(pmsetOutput: ""))

// 2. The row.
expect("no battery (desktop Mac): no row",
       lidSleepCheck(hasBattery: false, powerOffTicked: true, sleepDisabled: false) == nil)
expect("no battery, even with sleep off: no row",
       lidSleepCheck(hasBattery: false, powerOffTicked: true, sleepDisabled: true) == nil)
expect("unticked and sleep on: no row",
       lidSleepCheck(hasBattery: true, powerOffTicked: false, sleepDisabled: false) == nil)
expect("unticked and couldn't read: no row",
       lidSleepCheck(hasBattery: true, powerOffTicked: false, sleepDisabled: nil) == nil)

let ok = lidSleepCheck(hasBattery: true, powerOffTicked: true, sleepDisabled: true)
expect("ticked, sleep off: green", ok?.status == .ok, "\(String(describing: ok?.status))")
expect("green row says never put it in a bag", ok?.detail.contains("bag") == true, ok?.detail ?? "nil")
expect("green row mentions the countdown", ok?.detail.contains("countdown") == true, ok?.detail ?? "nil")
expect("green row: no button", ok?.action == nil)

let info = lidSleepCheck(hasBattery: true, powerOffTicked: false, sleepDisabled: true)
expect("unticked but sleep off: still shown, green, so a tech knows", info?.status == .ok)
expect("unticked but sleep off: doesn't talk about the countdown", info?.detail.contains("countdown") == false, info?.detail ?? "nil")

let warn = lidSleepCheck(hasBattery: true, powerOffTicked: true, sleepDisabled: false)
expect("ticked, sleep on: orange", warn?.status == .warn)
expect("orange row: the lid-closed sleep words", warn?.detail.contains("goes to sleep the moment the charger comes out") == true, warn?.detail ?? "nil")
if case .disableLidSleep? = warn?.action { expect("orange row: Turn on\u{2026}", warn?.action?.label == "Turn on\u{2026}") }
else { expect("orange row offers .disableLidSleep", false, "\(String(describing: warn?.action))") }
expect("orange row has the info text with the undo", warn?.info?.contains("disablesleep 0") == true)

let unknown = lidSleepCheck(hasBattery: true, powerOffTicked: true, sleepDisabled: nil)
expect("ticked, couldn't read: orange", unknown?.status == .warn)
expect("couldn't read: says so", unknown?.detail.contains("Couldn\u{2019}t read") == true, unknown?.detail ?? "nil")
expect("couldn't read: no admin button", unknown?.action == nil)

for c in [ok, info, warn, unknown].compactMap({ $0 }) {
    expect("id lidsleep, group Power & sleep: \(c.status)", c.id == "lidsleep" && c.group == "Power & sleep")
}

// 3. The command, its undo, and where the incident looks.
expect("command", commandLine("/usr/bin/pmset", lidSleepArgs) == "/usr/bin/pmset -a disablesleep 1",
       commandLine("/usr/bin/pmset", lidSleepArgs))
expect("undo", commandLine("/usr/bin/pmset", lidSleepUndoArgs) == "/usr/bin/pmset -a disablesleep 0")
expect("incident reads the pmset -g entry", passTitlesForCheck("lidsleep").contains("Sleep with the lid closed"))

print(failures == 0 ? "ALL PASS" : "\(failures) FAILED")
exit(failures == 0 ? 0 : 1)
