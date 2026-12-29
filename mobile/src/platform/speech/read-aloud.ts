import { useSyncExternalStore } from 'react'
import { AppState } from 'react-native'
import { OrcaReadAloud, type ReadAloudState } from '../../../modules/orca-read-aloud/src'
import { onDeviceSpeechLocale } from './on-device-speech-locale'
import { readAloudText } from './read-aloud-text'

// One reply is read at a time across the app, so its speaker button knows it owns the voice and
// leaving a chat can silence it wherever the row was drawn.
let speakingId: string | null = null
const listeners = new Set<() => void>()
let nativeHooked = false
let appStateHooked = false

function notify(): void {
  for (const listener of listeners) {
    listener()
  }
}

function setSpeakingId(next: string | null): void {
  if (speakingId === next) {
    return
  }
  speakingId = next
  notify()
}

function subscribe(listener: () => void): () => void {
  listeners.add(listener)
  return () => {
    listeners.delete(listener)
  }
}

function hookNative(): void {
  if (nativeHooked || !OrcaReadAloud) {
    return
  }
  nativeHooked = true
  OrcaReadAloud.addListener('onStateChange', (state: ReadAloudState) => {
    if (state.speaking) {
      if (state.id !== null) {
        setSpeakingId(state.id)
      }
      return
    }
    if (state.id === null || state.id === speakingId) {
      setSpeakingId(null)
    }
  })
}

function hookAppState(): void {
  if (appStateHooked) {
    return
  }
  appStateHooked = true
  // No background audio: leaving the app silences a reply like leaving its chat does.
  AppState.addEventListener('change', (state) => {
    if (state !== 'active') {
      stopReadAloud()
    }
  })
}

/** Whether this build has the native speech module (iOS with OrcaReadAloud linked). */
export function isReadAloudAvailable(): boolean {
  return OrcaReadAloud !== null
}

/** The reply currently being read, if any. For non-React callers and tests. */
export function getSpeakingReplyId(): string | null {
  return speakingId
}

/** Starts reading a bot/assistant reply, replacing whatever was being read. */
export function speakReply(id: string, text: string): void {
  const spoken = readAloudText(text)
  if (!spoken || !OrcaReadAloud) {
    return
  }
  hookNative()
  hookAppState()
  setSpeakingId(id)
  void OrcaReadAloud.speak(spoken, onDeviceSpeechLocale(), id).then(
    (started) => {
      if (!started && speakingId === id) {
        setSpeakingId(null)
      }
    },
    () => {
      if (speakingId === id) {
        setSpeakingId(null)
      }
    }
  )
}

/** Silences speech immediately; safe to call when nothing is speaking or the module is absent. */
export function stopReadAloud(): void {
  setSpeakingId(null)
  if (OrcaReadAloud) {
    void OrcaReadAloud.stop().catch(() => undefined)
  }
}

/** Speaker button behavior: stop this reply when it is speaking, else read it. */
export function toggleReplyReadAloud(id: string, text: string): void {
  if (speakingId === id) {
    stopReadAloud()
  } else {
    speakReply(id, text)
  }
}

/** The id of the reply being read, or null. Re-renders when speech starts or stops. */
export function useSpeakingReplyId(): string | null {
  return useSyncExternalStore(
    subscribe,
    () => speakingId,
    () => null
  )
}
