import { requireOptionalNativeModule, type NativeModule } from 'expo-modules-core'

export type ReadAloudState = {
  speaking: boolean
  /** The reply being read, or null once it stops. */
  id: string | null
}

type ReadAloudEvents = {
  onStateChange: (state: ReadAloudState) => void
}

declare class OrcaReadAloudModule extends NativeModule<ReadAloudEvents> {
  /** Starts reading `text` aloud with the system voice, replacing any reply already being read. */
  speak(text: string, locale: string, id: string): Promise<boolean>
  stop(): Promise<void>
  isSpeaking(): Promise<boolean>
}

/** Null on the web, Android and in binaries built before this module existed. */
export const OrcaReadAloud = requireOptionalNativeModule<OrcaReadAloudModule>('OrcaReadAloud')
