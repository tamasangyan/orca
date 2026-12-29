import Foundation

/// One reply to read aloud: a stable id so it is never read twice, and its words.
struct WatchSpeechItem: Equatable, Sendable {
  var id: String
  var text: String
}

enum WatchSpeechSettings {
  /// @AppStorage key for the persisted auto-read switch.
  static let autoReadKey = "orca.watch.autoRead"
}

enum WatchSpeechCopy {
  static let talk = "Talk"
  static let talkHint = "Dictate a message"
  static let listen = "Listen"
  static let listenHint = "Read the latest reply aloud"
  static let stop = "Stop reading"
  static let autoRead = "Auto-read"
  static let autoReadHint = "Read new replies aloud"
  static let unavailable = "Speech unavailable on this watch"
  static let dictationHint = "Tap the mic key, then speak."
}

enum WatchSpeech {
  /// What to say for a thread message: only an agent reply with visible words.
  static func speakableText(_ message: WatchThreadMessage) -> String? {
    guard message.role == .agent else { return nil }
    let text = message.text.trimmingCharacters(in: .whitespacesAndNewlines)
    return text.isEmpty ? nil : text
  }

  /// The newest agent reply in the loaded thread.
  static func latestAgentMessage(in messages: [WatchThreadMessage]) -> WatchSpeechItem? {
    for message in messages.reversed() {
      guard let text = speakableText(message) else { continue }
      return WatchSpeechItem(id: message.id, text: text)
    }
    return nil
  }

  /// The latest answer to read on demand, falling back to the session preview before history loads.
  static func latestAnswer(in messages: [WatchThreadMessage], fallback: String?) -> WatchSpeechItem? {
    if let latest = latestAgentMessage(in: messages) {
      return latest
    }
    guard let fallback else { return nil }
    let text = fallback.trimmingCharacters(in: .whitespacesAndNewlines)
    return text.isEmpty ? nil : WatchSpeechItem(id: "session.latest", text: text)
  }
}

/// Decides when a newly arrived agent reply should be read aloud.
///
/// The first observation of a session records what is already there as the baseline, so opening a
/// thread or launching the app never reads stale history. Later observations return only the newest
/// agent message when its id has not been seen before. User messages and repeated ids are ignored.
struct WatchAutoReadTracker: Equatable {
  private var sessionKey: String?
  private var seen: Set<String> = []
  private var lastSpokenId: String?
  private var baselined = false

  mutating func observe(
    sessionKey: String,
    messages: [WatchThreadMessage],
    autoRead: Bool
  ) -> WatchSpeechItem? {
    if self.sessionKey != sessionKey {
      self.sessionKey = sessionKey
      seen = []
      lastSpokenId = nil
      baselined = false
    }
    let replies = messages.compactMap { message -> WatchSpeechItem? in
      guard let text = WatchSpeech.speakableText(message) else { return nil }
      return WatchSpeechItem(id: message.id, text: text)
    }
    guard baselined else {
      baselined = true
      seen = Set(replies.map(\.id))
      lastSpokenId = replies.last?.id
      return nil
    }
    let unseen = replies.filter { !seen.contains($0.id) }
    seen.formUnion(unseen.map(\.id))
    guard let newest = replies.last, unseen.contains(where: { $0.id == newest.id }) else {
      return nil
    }
    guard autoRead, newest.id != lastSpokenId else {
      return nil
    }
    lastSpokenId = newest.id
    return newest
  }
}
