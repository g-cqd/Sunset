import Testing

@testable import SunsetCore

/// The host takes the replies after every read of the program's output, and there are none almost every time: taking none
/// costs nothing. It made a new buffer each time once the terminal had replied once (an `Array` of the kept one shared its
/// storage, so emptying it while keeping its capacity copied it), an allocation per read.
@Suite("Taking the replies")
struct TakeRepliesTests {
    @Test("A reply is taken once, in order")
    func takenOnce() {
        var terminal = Terminal(columns: 20, rows: 4)
        terminal.feed("\u{1B}[5n\u{1B}[6n")
        #expect(String(decoding: terminal.takeReplies(), as: UTF8.self) == "\u{1B}[0n\u{1B}[1;1R")
        #expect(terminal.takeReplies().isEmpty)
    }

    @Test("Taking no reply keeps the buffer the replies are written into")
    func noneTakenKeepsTheBuffer() {
        var terminal = Terminal(columns: 20, rows: 4)
        terminal.feed("\u{1B}[5n")
        _ = terminal.takeReplies()
        let kept = terminal.screen.replies.withUnsafeBufferPointer { UInt(bitPattern: $0.baseAddress) }
        #expect(terminal.takeReplies().isEmpty)
        let after = terminal.screen.replies.withUnsafeBufferPointer { UInt(bitPattern: $0.baseAddress) }
        #expect(after == kept)
    }
}
