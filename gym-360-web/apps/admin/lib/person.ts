type Named = { firstName: string; lastName: string };

/** Somebody's name as written: many people here go by one name. */
export const fullName = ({ firstName, lastName }: Named) => [firstName, lastName].filter(Boolean).join(' ');

/** The letters in the circle beside a name. */
export const initials = ({ firstName, lastName }: Named) => `${firstName.charAt(0)}${lastName.charAt(0)}`;
