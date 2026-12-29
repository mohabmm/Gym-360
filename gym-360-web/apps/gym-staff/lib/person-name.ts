/** A name as the desk types it, in two boxes: «عبد الرحمن» stays whole. */
export interface TypedName {
  firstName: string;
  lastName: string;
}

const tidy = (text: string) => text.trim().replace(/\s+/g, ' ');

/** The two boxes as the server takes them. With one name only, nothing is made up for the other. */
export const typedName = ({ firstName, lastName }: TypedName): TypedName => ({ firstName: tidy(firstName), lastName: tidy(lastName) });

export const fullName = (name: TypedName) => {
  const { firstName, lastName } = typedName(name);
  return [firstName, lastName].filter(Boolean).join(' ');
};
