import Carbon
import Foundation
// Turns on secure event input for argv[1] seconds, and always turns it off on exit.
let seconds = Double(CommandLine.arguments.dropFirst().first ?? "5") ?? 5
func off(_ signal: Int32) { DisableSecureEventInput(); exit(0) }
signal(SIGTERM, off); signal(SIGINT, off); signal(SIGHUP, off)
atexit { DisableSecureEventInput() }
let status = EnableSecureEventInput()
print("enable status \(status), IsSecureEventInputEnabled=\(IsSecureEventInputEnabled())"); fflush(stdout)
Thread.sleep(forTimeInterval: seconds)
DisableSecureEventInput()
print("disabled"); fflush(stdout)
