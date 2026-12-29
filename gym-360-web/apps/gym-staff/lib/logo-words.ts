/** A gym without a picture has its name for a logo: the first word on top, the rest below, six letters each. */
export function logoWords(gymName: string) {
  const [first = '', ...rest] = gymName.trim().split(/\s+/);
  return { top: first.toUpperCase().slice(0, 6), bottom: rest.join(' ').toUpperCase().slice(0, 6) };
}
