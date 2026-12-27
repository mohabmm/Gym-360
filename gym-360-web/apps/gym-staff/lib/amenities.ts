/** What most gyms have, offered as ready choices. Anything else the gym adds is listed after them. */
export const COMMON_AMENITIES = [
  { icon: '🅿️', label: 'Parking' },
  { icon: '🚿', label: 'Showers' },
  { icon: '🔐', label: 'Lockers' },
  { icon: '📶', label: 'WiFi' },
  { icon: '🧖', label: 'Sauna' },
  { icon: '♨️', label: 'Steam Room' },
  { icon: '🛁', label: 'Jacuzzi' },
  { icon: '🏊', label: 'Pool' },
  { icon: '🧃', label: 'Juice Bar' },
  { icon: '🛍️', label: 'Pro Shop' },
  { icon: '👩', label: 'Ladies Floor' },
] as const;

const sameName = (a: string, b: string) => a.toLowerCase() === b.toLowerCase();

/** Every box on the form: the common ones, then the gym's own. */
export function amenityChoices(own: readonly string[]) {
  const added = own.filter((name) => !COMMON_AMENITIES.some((a) => sameName(a.label, name)));
  return [...COMMON_AMENITIES, ...added.map((label) => ({ icon: '✨', label }))];
}

export const hasAmenity = (chosen: readonly string[], name: string) => chosen.some((c) => sameName(c, name));

/** Ticks or unticks one. */
export const toggleAmenity = (chosen: readonly string[], name: string) =>
  hasAmenity(chosen, name) ? chosen.filter((c) => !sameName(c, name)) : [...chosen, name];

/** Adds what was typed, once, and under the common name when it is one ("wifi" is "WiFi"). */
export function addAmenity(chosen: readonly string[], typed: string) {
  const name = typed.trim();
  if (!name || hasAmenity(chosen, name)) return [...chosen];
  return [...chosen, COMMON_AMENITIES.find((a) => sameName(a.label, name))?.label ?? name];
}
