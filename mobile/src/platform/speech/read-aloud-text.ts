/** Reply text as speech should hear it: one line, with surrounding whitespace removed. */
export function readAloudText(text: string): string {
  return text.replace(/\s+/g, ' ').trim()
}
