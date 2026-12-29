import { Activity, memo, useEffect, useState } from 'react'
import { useRouteShown } from '../../navigation/route-shown'
import { stopReadAloud } from '../../platform/speech/read-aloud'
import {
  MobileNativeChatOverlayContent,
  type MobileNativeChatOverlayProps
} from './MobileNativeChatOverlay'

// Freeze props while hidden so the starved lane never re-renders the hidden tree, without render-phase setState/ref mutation.
const FrozenWhenHiddenOverlayContent = memo(
  ({ hidden: _hidden, ...props }: MobileNativeChatOverlayProps & { hidden: boolean }) => (
    <MobileNativeChatOverlayContent {...props} />
  ),
  (_prev, next) => next.hidden
)

// Hide the last chat behind its terminal instead of unmounting it, so returning keeps its rows and parsed markdown.
// Under another screen too: a reply streaming into a covered chat lands in its state and draws on return.
export function MobileNativeChatOverlay(
  props: MobileNativeChatOverlayProps
): React.JSX.Element | null {
  const shown = props.controller.showNativeChat
  const routeShown = useRouteShown()
  const visible = shown && routeShown
  const [mounted, setMounted] = useState(shown)
  if (shown && !mounted) {
    setMounted(true)
  }
  // Leaving the chat (switching tabs, covering it, or unmounting) silences the reply being read.
  useEffect(() => {
    if (!visible) {
      stopReadAloud()
    }
  }, [visible])
  useEffect(() => () => stopReadAloud(), [])
  if (!mounted && !shown) {
    return null
  }
  return (
    <Activity mode={visible ? 'visible' : 'hidden'}>
      <FrozenWhenHiddenOverlayContent {...props} hidden={!visible} />
    </Activity>
  )
}
