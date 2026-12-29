import { vi } from 'vitest'

// Native SVG's generated components import Flow-only native subpaths outside the RN host mocks.
vi.mock('react-native-svg', () => ({
  default: 'Svg',
  Svg: 'Svg',
  Circle: 'Circle',
  Defs: 'Defs',
  Ellipse: 'Ellipse',
  G: 'G',
  LinearGradient: 'LinearGradient',
  Path: 'Path',
  Rect: 'Rect',
  Stop: 'Stop'
}))

// The reserved-regions module is iOS-only native code; tests run as a platform without it.
vi.mock('./modules/orca-reserved-regions/src', () => ({ OrcaReservedRegions: null }))
// Read-aloud is iOS-only native speech; tests run without a speech synthesizer.
vi.mock('./modules/orca-read-aloud/src', () => ({ OrcaReadAloud: null }))

Object.assign(globalThis, { IS_REACT_ACT_ENVIRONMENT: true })
