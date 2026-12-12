import AraCore
import AraPlatform
import Darwin

// Gives macOS its shortcuts back when AraUtils ends without doing so itself, even by force.
//
// AraUtils holds the other end of standard input open for as long as it lives, and writes which
// shortcuts it has switched off. This process does nothing until that end closes.

// Ctrl-C in a terminal reaches the whole group; AraUtils ending is the only thing that counts.
signal(SIGINT, SIG_IGN)
signal(SIGHUP, SIG_IGN)

var received = ""
var buffer = [UInt8](repeating: 0, count: 256)
while true {
    let count = read(STDIN_FILENO, &buffer, buffer.count)
    if count < 0, errno == EINTR { continue }
    guard count > 0 else { break }
    received += String(decoding: buffer.prefix(count), as: UTF8.self)
    // Only the last complete line matters, and this runs for weeks.
    if received.utf8.count > 1024 { received = GuardProtocol.line(GuardProtocol.taken(in: received)) }
}
for id in GuardProtocol.taken(in: received) { SystemShortcuts.setEnabled(true, id: id) }
