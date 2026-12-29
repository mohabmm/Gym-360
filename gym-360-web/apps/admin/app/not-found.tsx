'use client';

import Link from 'next/link';
import { useAdminText } from '@/lib/admin-text';

export default function NotFound() {
  const t = useAdminText();
  return (
    <div className="flex flex-col items-center justify-center min-h-screen text-center px-4">
      <h1 className="text-6xl font-bold text-muted-foreground mb-4">404</h1>
      <h2 className="text-xl font-semibold mb-2">{t.notFound}</h2>
      <p className="text-muted-foreground mb-6">
        {t.notFoundHint}
      </p>
      <Link
        href="/"
        className="inline-flex items-center justify-center h-10 px-6 rounded-xl bg-primary text-primary-foreground font-medium text-sm hover:bg-primary/90 transition-colors"
      >
        {t.home}
      </Link>
    </div>
  );
}
