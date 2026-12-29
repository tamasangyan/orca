import AVFoundation
import ExpoModulesCore

public class OrcaReadAloudModule: Module {
  private let speaker = OrcaReadAloudSpeaker()

  public func definition() -> ModuleDefinition {
    Name("OrcaReadAloud")
    Events("onStateChange")

    OnCreate {
      self.speaker.onStateChange = { [weak self] state in
        self?.sendEvent("onStateChange", state)
      }
    }

    OnDestroy {
      DispatchQueue.main.async { [weak self] in
        self?.speaker.stop()
      }
    }

    OnAppEntersBackground {
      DispatchQueue.main.async { [weak self] in
        self?.speaker.stop()
      }
    }

    AsyncFunction("speak") { (text: String, locale: String, id: String) -> Bool in
      self.speaker.speak(text: text, locale: locale, id: id)
    }.runOnQueue(.main)

    AsyncFunction("stop") {
      self.speaker.stop()
    }.runOnQueue(.main)

    AsyncFunction("isSpeaking") { () -> Bool in
      self.speaker.isSpeaking
    }.runOnQueue(.main)
  }
}

/// Reads one reply at a time with the system voice. Main-thread only: the module runs every call
/// on the main queue and AVSpeechSynthesizer calls its delegate on the main thread.
final class OrcaReadAloudSpeaker: NSObject, AVSpeechSynthesizerDelegate {
  var onStateChange: (([String: Any]) -> Void)?

  private let synthesizer = AVSpeechSynthesizer()
  private var currentUtterance: AVSpeechUtterance?
  private var currentId: String?

  override init() {
    super.init()
    synthesizer.delegate = self
  }

  var isSpeaking: Bool {
    synthesizer.isSpeaking
  }

  @discardableResult
  func speak(text: String, locale: String, id: String) -> Bool {
    let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmed.isEmpty else {
      return false
    }
    if synthesizer.isSpeaking || synthesizer.isPaused {
      synthesizer.stopSpeaking(at: .immediate)
    }
    configureAudioSession()
    let utterance = AVSpeechUtterance(string: trimmed)
    utterance.voice = Self.voice(locale: locale)
    utterance.rate = AVSpeechUtteranceDefaultSpeechRate
    currentUtterance = utterance
    currentId = id.isEmpty ? nil : id
    synthesizer.speak(utterance)
    emit(speaking: true, id: currentId)
    return true
  }

  func stop() {
    let wasActive = currentUtterance != nil || synthesizer.isSpeaking || synthesizer.isPaused
    currentUtterance = nil
    currentId = nil
    if synthesizer.isSpeaking || synthesizer.isPaused {
      synthesizer.stopSpeaking(at: .immediate)
    }
    deactivateAudioSession()
    if wasActive {
      emit(speaking: false, id: nil)
    }
  }

  /// The app's language when a voice exists for it, then its bare language code, else the system default.
  private static func voice(locale: String) -> AVSpeechSynthesisVoice? {
    var candidates: [String] = []
    let trimmed = locale.trimmingCharacters(in: .whitespacesAndNewlines)
    if !trimmed.isEmpty {
      candidates.append(trimmed)
      if let dash = trimmed.firstIndex(of: "-") {
        candidates.append(String(trimmed[..<dash]))
      }
    }
    if let preferred = Locale.preferredLanguages.first {
      candidates.append(preferred)
      if let dash = preferred.firstIndex(of: "-") {
        candidates.append(String(preferred[..<dash]))
      }
    }
    for language in candidates {
      if let voice = AVSpeechSynthesisVoice(language: language) {
        return voice
      }
    }
    return nil
  }

  private func configureAudioSession() {
    let session = AVAudioSession.sharedInstance()
    try? session.setCategory(.playback, mode: .spokenAudio, options: [.duckOthers])
    try? session.setActive(true)
  }

  private func deactivateAudioSession() {
    try? AVAudioSession.sharedInstance().setActive(false, options: [.notifyOthersOnDeactivation])
  }

  private func emit(speaking: Bool, id: String?) {
    var payload: [String: Any] = ["speaking": speaking, "id": NSNull()]
    if let id {
      payload["id"] = id
    }
    onStateChange?(payload)
  }

  private func complete(_ utterance: AVSpeechUtterance) {
    // A cancel callback from a reply we already replaced must not clear the new one.
    guard utterance === currentUtterance else { return }
    currentUtterance = nil
    currentId = nil
    deactivateAudioSession()
    emit(speaking: false, id: nil)
  }

  func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
    complete(utterance)
  }

  func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
    complete(utterance)
  }
}
