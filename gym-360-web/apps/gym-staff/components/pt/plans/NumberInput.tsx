'use client';

import { useState, type InputHTMLAttributes } from 'react';

interface Props extends Omit<InputHTMLAttributes<HTMLInputElement>, 'value' | 'onChange' | 'onBlur' | 'type'> {
  value: number | null | undefined;
  onValue: (value: number) => void;
  /** Called when the box is left empty; without it the last number comes back. */
  onEmpty?: () => void;
  /** Take the number only when the person leaves the box: half a number ("1" of "12") would already change the plan. */
  whenDone?: boolean;
}

/** A number box that can be emptied while typing: clearing "3" to type "4" must give 4, not 14. */
export function NumberInput({ value, onValue, onEmpty, whenDone = false, ...input }: Props) {
  const [typed, setTyped] = useState<string | null>(null);
  const take = (text: string) => (text === '' ? onEmpty?.() : onValue(Number(text)));
  return (
    <input
      {...input}
      type="number"
      value={typed ?? value ?? ''}
      onChange={(e) => {
        setTyped(e.target.value);
        if (!whenDone) take(e.target.value);
      }}
      onBlur={() => {
        if (whenDone && typed !== null) take(typed);
        setTyped(null);
      }}
    />
  );
}
