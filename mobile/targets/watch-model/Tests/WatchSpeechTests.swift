import XCTest
@testable import OrcaWatchModel

final class WatchSpeechTests: XCTestCase {
  private func message(_ id: String, _ role: WatchThreadMessage.Role, _ text: String) -> WatchThreadMessage {
    WatchThreadMessage(id: id, role: role, text: text, at: 1)
  }

  func testLatestAnswerSkipsUserMessagesAndEmptyReplies() {
    let messages = [
      message("a1", .agent, "First answer"),
      message("u1", .user, "My question"),
      message("a2", .agent, "  \n "),
      message("u2", .user, "Another question")
    ]
    XCTAssertEqual(WatchSpeech.latestAgentMessage(in: messages),
                   WatchSpeechItem(id: "a1", text: "First answer"))
    XCTAssertEqual(WatchSpeech.latestAnswer(in: messages, fallback: "Preview"),
                   WatchSpeechItem(id: "a1", text: "First answer"))
    XCTAssertNil(WatchSpeech.latestAgentMessage(in: [message("u1", .user, "Words from me")]))
    XCTAssertEqual(WatchSpeech.latestAnswer(in: [], fallback: "  Preview\n"),
                   WatchSpeechItem(id: "session.latest", text: "Preview"))
    XCTAssertNil(WatchSpeech.latestAnswer(in: [], fallback: "   "))
    XCTAssertNil(WatchSpeech.latestAnswer(in: [], fallback: nil))
  }

  func testSpeakableTextTrimsAgentRepliesOnly() {
    XCTAssertEqual(WatchSpeech.speakableText(message("a1", .agent, "  Done.\n")), "Done.")
    XCTAssertNil(WatchSpeech.speakableText(message("a2", .agent, "  ")))
    XCTAssertNil(WatchSpeech.speakableText(message("u1", .user, "Done.")))
  }

  func testAutoReadBaselinesStaleHistoryThenSpeaksOnlyNewReplies() {
    var tracker = WatchAutoReadTracker()
    let history = [
      message("u1", .user, "Hello"),
      message("a1", .agent, "Welcome back")
    ]
    // Opening the thread records history without reading it.
    XCTAssertNil(tracker.observe(sessionKey: "s1", messages: history, autoRead: true))
    // The same page polled again stays quiet.
    XCTAssertNil(tracker.observe(sessionKey: "s1", messages: history, autoRead: true))
    // Older messages prepended by paging never trigger speech.
    let paged = [message("a0", .agent, "Older answer")] + history
    XCTAssertNil(tracker.observe(sessionKey: "s1", messages: paged, autoRead: true))

    let withReply = paged + [message("u2", .user, "Continue"), message("a2", .agent, "All set")]
    XCTAssertEqual(tracker.observe(sessionKey: "s1", messages: withReply, autoRead: true),
                   WatchSpeechItem(id: "a2", text: "All set"))
    // Polling the same reply does not read it twice.
    XCTAssertNil(tracker.observe(sessionKey: "s1", messages: withReply, autoRead: true))
    // A user message alone is never spoken.
    let userOnly = withReply + [message("u3", .user, "Thanks")]
    XCTAssertNil(tracker.observe(sessionKey: "s1", messages: userOnly, autoRead: true))
    // The agent's next reply is new, so it is spoken.
    let next = userOnly + [message("a3", .agent, "You're welcome")]
    XCTAssertEqual(tracker.observe(sessionKey: "s1", messages: next, autoRead: true),
                   WatchSpeechItem(id: "a3", text: "You're welcome"))
  }

  func testAutoReadOffMarksRepliesSeenWithoutRetroactiveSpeech() {
    var tracker = WatchAutoReadTracker()
    XCTAssertNil(tracker.observe(sessionKey: "s1", messages: [message("a1", .agent, "Old")], autoRead: false))
    let withReply = [message("a1", .agent, "Old"), message("a2", .agent, "New")]
    XCTAssertNil(tracker.observe(sessionKey: "s1", messages: withReply, autoRead: false))
    // Turning auto-read on later must not blurt the reply that already arrived.
    XCTAssertNil(tracker.observe(sessionKey: "s1", messages: withReply, autoRead: true))
    let next = withReply + [message("a3", .agent, "Later")]
    XCTAssertEqual(tracker.observe(sessionKey: "s1", messages: next, autoRead: true),
                   WatchSpeechItem(id: "a3", text: "Later"))
  }

  func testAutoReadSpeaksFirstReplyAfterEmptyBaseline() {
    var tracker = WatchAutoReadTracker()
    XCTAssertNil(tracker.observe(sessionKey: "s1", messages: [], autoRead: true))
    XCTAssertNil(tracker.observe(sessionKey: "s1", messages: [message("u1", .user, "Hi")], autoRead: true))
    let reply = [message("u1", .user, "Hi"), message("a1", .agent, "Hello")]
    XCTAssertEqual(tracker.observe(sessionKey: "s1", messages: reply, autoRead: true),
                   WatchSpeechItem(id: "a1", text: "Hello"))
  }

  func testAutoReadBaselinesAgainForAnotherSession() {
    var tracker = WatchAutoReadTracker()
    XCTAssertNil(tracker.observe(sessionKey: "s1", messages: [], autoRead: true))
    XCTAssertNil(tracker.observe(sessionKey: "s2", messages: [message("a1", .agent, "Elsewhere")], autoRead: true))
    let reply = [message("a1", .agent, "Elsewhere"), message("a2", .agent, "Fresh")]
    XCTAssertEqual(tracker.observe(sessionKey: "s2", messages: reply, autoRead: true),
                   WatchSpeechItem(id: "a2", text: "Fresh"))
    // Returning to the first session baselines its current history instead of reading it.
    XCTAssertNil(tracker.observe(sessionKey: "s1", messages: [message("a9", .agent, "While away")], autoRead: true))
  }

  func testAutoReadSpeaksWhenAResetPageBringsAnUnseenReply() {
    var tracker = WatchAutoReadTracker()
    XCTAssertNil(tracker.observe(sessionKey: "s1", messages: [message("a1", .agent, "Old")], autoRead: true))
    // A reset tail page whose newest reply was already seen stays quiet, even with older ids unseen.
    XCTAssertNil(tracker.observe(sessionKey: "s1", messages: [message("a0", .agent, "Older"), message("a1", .agent, "Old")], autoRead: true))
    // A new reply in the reset transcript is read.
    XCTAssertEqual(tracker.observe(sessionKey: "s1", messages: [message("a2", .agent, "New")], autoRead: true),
                   WatchSpeechItem(id: "a2", text: "New"))
  }

  func testAutoReadDoesNotRepeatAfterResetToTheSameReply() {
    var tracker = WatchAutoReadTracker()
    let history = [message("a1", .agent, "Answer")]
    XCTAssertNil(tracker.observe(sessionKey: "s1", messages: history, autoRead: true))
    let reply = history + [message("a2", .agent, "Answer two")]
    XCTAssertEqual(tracker.observe(sessionKey: "s1", messages: reply, autoRead: true),
                   WatchSpeechItem(id: "a2", text: "Answer two"))
    XCTAssertNil(tracker.observe(sessionKey: "s1", messages: [message("a2", .agent, "Answer two")], autoRead: true))
  }
}
