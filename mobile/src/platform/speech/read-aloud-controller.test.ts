import { beforeEach, describe, expect, it, vi } from 'vitest'

vi.mock('react-native', () => ({
  AppState: { addEventListener: () => ({ remove: () => {} }) }
}))

type State = { speaking: boolean; id: string | null }

const native = vi.hoisted(() => {
  const listeners = new Set<(state: State) => void>()
  return {
    listeners,
    speak: vi.fn(async (_text: string, _locale: string, _id: string) => true),
    stop: vi.fn(async () => undefined),
    isSpeaking: vi.fn(async () => false),
    addListener: vi.fn((_event: string, listener: (state: State) => void) => {
      listeners.add(listener)
      return { remove: () => listeners.delete(listener) }
    })
  }
})

async function loadReadAloud() {
  vi.resetModules()
  vi.doMock('../../../modules/orca-read-aloud/src', () => ({ OrcaReadAloud: native }))
  vi.doMock('./on-device-speech-locale', () => ({ onDeviceSpeechLocale: () => 'en-US' }))
  return import('./read-aloud')
}

describe('read-aloud controller', () => {
  beforeEach(() => {
    native.listeners.clear()
    native.speak.mockClear()
    native.stop.mockClear()
    native.addListener.mockClear()
  })

  it('speaks collapsed text with the phone locale and remembers the reply id', async () => {
    const readAloud = await loadReadAloud()
    readAloud.speakReply('m1', '  First line.\n\nSecond line. ')
    expect(native.speak).toHaveBeenCalledWith('First line. Second line.', 'en-US', 'm1')
    expect(readAloud.getSpeakingReplyId()).toBe('m1')
    expect(readAloud.isReadAloudAvailable()).toBe(true)
  })

  it('toggles the same reply between speaking and stopped', async () => {
    const readAloud = await loadReadAloud()
    readAloud.toggleReplyReadAloud('m1', 'Hello')
    expect(readAloud.getSpeakingReplyId()).toBe('m1')
    readAloud.toggleReplyReadAloud('m1', 'Hello')
    expect(native.stop).toHaveBeenCalledTimes(1)
    expect(readAloud.getSpeakingReplyId()).toBeNull()
  })

  it('switches to another reply without stopping the new one', async () => {
    const readAloud = await loadReadAloud()
    readAloud.speakReply('m1', 'First')
    readAloud.toggleReplyReadAloud('m2', 'Second')
    expect(native.speak).toHaveBeenLastCalledWith('Second', 'en-US', 'm2')
    expect(native.stop).not.toHaveBeenCalled()
    expect(readAloud.getSpeakingReplyId()).toBe('m2')
  })

  it('clears the id when the native voice finishes or cannot start', async () => {
    const readAloud = await loadReadAloud()
    readAloud.speakReply('m1', 'Hello')
    for (const listener of native.listeners) {
      listener({ speaking: false, id: 'm1' })
    }
    expect(readAloud.getSpeakingReplyId()).toBeNull()

    native.speak.mockResolvedValueOnce(false)
    readAloud.speakReply('m2', 'Nothing to say')
    await Promise.resolve()
    expect(readAloud.getSpeakingReplyId()).toBeNull()
  })

  it('ignores blank replies', async () => {
    const readAloud = await loadReadAloud()
    readAloud.speakReply('m1', ' \n ')
    expect(native.speak).not.toHaveBeenCalled()
    expect(readAloud.getSpeakingReplyId()).toBeNull()
  })
})
