import { Pressable } from 'react-native'
import { Square, Volume2 } from 'lucide-react-native'
import {
  chatActionButton,
  chatActionEnd,
  chatActionIcon,
  chatActionStart
} from '../../../../components/code-presentation/MobileSourceCopyButton'
import { pressedStyle } from '../../../../theme/mobile-theme'
import { useMobileColors } from '../../../../theme/use-mobile-color-scheme'
import { useMobileTranslation } from '../../../../i18n/use-mobile-translation'
import { toggleReplyReadAloud, useSpeakingReplyId } from '../../../../platform/speech/read-aloud'

/** Speaker button under a bot/assistant reply: reads it aloud, and stops it while speaking. */
export function MobileNativeChatReadAloudButton({
  messageId,
  text,
  first = false
}: {
  messageId: string
  text: string
  /** The row's first action reaches outward for the rest of its 44 pt target. */
  first?: boolean
}): React.JSX.Element {
  const colors = useMobileColors()
  const t = useMobileTranslation()
  const speakingId = useSpeakingReplyId()
  const speaking = speakingId === messageId
  const label = speaking
    ? t('chat.message.stopReading', 'Stop reading')
    : t('chat.message.readAloud', 'Read aloud')
  const Icon = speaking ? Square : Volume2
  return (
    <Pressable
      style={({ pressed }) => [
        chatActionButton,
        first && chatActionStart,
        chatActionEnd,
        pressed && pressedStyle
      ]}
      accessibilityRole="button"
      accessibilityLabel={label}
      accessibilityState={{ selected: speaking }}
      onPress={() => toggleReplyReadAloud(messageId, text)}
    >
      <Icon
        {...chatActionIcon}
        color={speaking ? colors.accentBlue : colors.textMuted}
        fill={speaking ? colors.accentBlue : 'none'}
      />
    </Pressable>
  )
}
