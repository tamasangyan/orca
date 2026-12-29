import AVFoundation
import Combine

/// Reads one reply at a time with the watch's system voice. Main-thread only; a no-op when the
/// watch reports no installed voices, so an unavailable device stays silent instead of crashing.
final class WatchSpeechReader: NSObject, ObservableObject, AVSpeechSynthesizerDelegate {
  @Published private(set) var isSpeaking = false
  @Published private(set) var speakingId: String?
  let isAvailable: Bool

  private let synthesizer = AVSpeechSynthesizer()
  private var currentUtterance: AVSpeechUtterance?

  override init() {
    isAvailable = !AVSpeechSynthesisVoice.speechVoices().isEmpty
    super.init()
    synthesizer.delegate = self
  }

  func speak(_ item: WatchSpeechItem) {
    guard isAvailable else { return }
    let text = item.text.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !text.isEmpty else { return }
    if synthesizer.isSpeaking || synthesizer.isPaused {
      synthesizer.stopSpeaking(at: .immediate)
    }
    let utterance = AVSpeechUtterance(string: text)
    utterance.voice = WatchSpeechReader.preferredVoice()
    utterance.rate = AVSpeechUtteranceDefaultSpeechRate
    currentUtterance = utterance
    speakingId = item.id
    isSpeaking = true
    synthesizer.speak(utterance)
  }

  func stop() {
    if synthesizer.isSpeaking || synthesizer.isPaused {
      synthesizer.stopSpeaking(at: .immediate)
    }
    currentUtterance = nil
    if isSpeaking {
      isSpeaking = false
    }
    if speakingId != nil {
      speakingId = nil
    }
  }

  func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
    finish(utterance)
  }

  func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
    finish(utterance)
  }

  private func finish(_ utterance: AVSpeechUtterance) {
    // A cancel callback from a reply we already replaced must not clear the new one.
    guard utterance === currentUtterance else { return }
    currentUtterance = nil
    if isSpeaking {
      isSpeaking = false
    }
    if speakingId != nil {
      speakingId = nil
    }
  }

  /// The app's first preferred language, then its bare language code, else the system default voice.
  private static func preferredVoice() -> AVSpeechSynthesisVoice? {
    let language = Locale.preferredLanguages.first ?? Locale.current.identifier
    if let voice = AVSpeechSynthesisVoice(language: language) {
      return voice
    }
    if let dash = language.firstIndex(of: "-") {
      let bare = String(language[..<dash])
      if let voice = AVSpeechSynthesisVoice(language: bare) {
        return voice
      }
    }
    return nil
  }
}
