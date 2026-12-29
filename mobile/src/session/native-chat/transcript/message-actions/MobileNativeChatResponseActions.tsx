import { useContext } from 'react'
import { Pressable } from 'react-native'
import { Ellipsis } from 'lucide-react-native'
import type { NativeChatMessage } from '../../../../../../src/shared/native-chat/native-chat-types'
import {
  chatActionButton,
  chatActionEnd,
  chatActionIcon,
  chatActionStart,
  MobileSourceCopyButton
} from '../../../../components/code-presentation/MobileSourceCopyButton'
import { pressedStyle } from '../../../../theme/mobile-theme'
import { useMobileColors } from '../../../../theme/use-mobile-color-scheme'
import { useMobileTranslation } from '../../../../i18n/use-mobile-translation'
import { isReadAloudAvailable } from '../../../../platform/speech/read-aloud'
import { readAloudText } from '../../../../platform/speech/read-aloud-text'
import { MobileNativeChatRowOverlaysContext } from './mobile-native-chat-row-overlays'
import { MobileNativeChatReadAloudButton } from './MobileNativeChatReadAloudButton'

/** Read aloud, Copy, then ⋯ for the rest (time, select, fork), under an agent's reply. */
export function MobileNativeChatResponseActions({
  message,
  copyText
}: {
  message: NativeChatMessage
  copyText: string
}): React.JSX.Element {
  const colors = useMobileColors()
  const t = useMobileTranslation()
  const { openActions } = useContext(MobileNativeChatRowOverlaysContext)
  const canRead =
    isReadAloudAvailable() && message.role === 'assistant' && readAloudText(copyText).length > 0
  return (
    <>
      {canRead ? (
        <MobileNativeChatReadAloudButton messageId={message.id} text={copyText} first />
      ) : null}
      {copyText.length > 0 ? (
        <MobileSourceCopyButton
          key={message.id}
          text={copyText}
          chatAction
          chatActionFirst={!canRead}
          accessibilityLabel={t('chat.message.copyMessage', 'Copy message')}
        />
      ) : null}
      <Pressable
        style={({ pressed }) => [
          chatActionButton,
          !canRead && copyText.length === 0 && chatActionStart,
          chatActionEnd,
          pressed && pressedStyle
        ]}
        accessibilityRole="button"
        accessibilityLabel={t('chat.message.moreActions', 'More actions')}
        onPress={() => openActions(message, 'press')}
      >
        <Ellipsis {...chatActionIcon} color={colors.textMuted} />
      </Pressable>
    </>
  )
}
