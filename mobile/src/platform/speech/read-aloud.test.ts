import { describe, expect, it } from 'vitest'
import { readAloudText } from './read-aloud-text'

describe('readAloudText', () => {
  it('collapses line breaks and repeated spaces into one spoken line', () => {
    expect(readAloudText('  First line.\n\nSecond\tline.  ')).toBe('First line. Second line.')
  })

  it('returns an empty string for blank text', () => {
    expect(readAloudText(' \n\t ')).toBe('')
    expect(readAloudText('')).toBe('')
  })
})
