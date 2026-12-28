'use client';

import Link from 'next/link';
import { KeyRound } from 'lucide-react';
import { NEW_PASSWORD_PATH } from '../lib/new-password';
import { useNewPasswordText } from '../lib/new-password-text';

/** The key at the top of every page: where anybody changes their password. */
export function NewPasswordLink() {
  const { changeTitle } = useNewPasswordText();
  return (
    <Link href={NEW_PASSWORD_PATH} title={changeTitle} aria-label={changeTitle} className="rounded-lg p-2 text-muted-foreground hover:bg-accent hover:text-foreground">
      <KeyRound className="h-4 w-4" />
    </Link>
  );
}
