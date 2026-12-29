import type { Metadata } from 'next';
import { cookies } from 'next/headers';
import {
  DEFAULT_LOCALE,
  LOCALE_COOKIE,
  THEME_COOKIE,
  THEME_BOOTSTRAP_SCRIPT,
  directionFor,
  initialHtmlClass,
  isLocale,
  isThemePref,
} from '@gym360/ui';
import { siteText } from '@/lib/site-text';
import './globals.css';
import { Providers } from './providers';

const ICONS: Metadata['icons'] = {
  icon: [
    { url: '/logo.svg', type: 'image/svg+xml' },
    { url: '/favicon-32x32.png', sizes: '32x32', type: 'image/png' },
    { url: '/favicon-16x16.png', sizes: '16x16', type: 'image/png' },
    { url: '/android-chrome-192x192.png', sizes: '192x192', type: 'image/png' },
    { url: '/android-chrome-512x512.png', sizes: '512x512', type: 'image/png' },
  ],
  apple: [{ url: '/apple-touch-icon.png', sizes: '180x180', type: 'image/png' }],
  shortcut: '/favicon-32x32.png',
};

function chosenLocale() {
  const asked = cookies().get(LOCALE_COOKIE)?.value;
  return isLocale(asked) ? asked : DEFAULT_LOCALE;
}

export function generateMetadata(): Metadata {
  const t = siteText(chosenLocale());
  return { title: `Gym 360 — ${t.portal}`, description: t.portal, icons: ICONS };
}

export default function RootLayout({
  children,
}: {
  children: React.ReactNode;
}) {
  const cookieStore = cookies();
  const locale = chosenLocale();
  const dir = directionFor(locale);

  const rawTheme = cookieStore.get(THEME_COOKIE)?.value;
  const themePref = isThemePref(rawTheme) ? rawTheme : 'system';
  const htmlClass = initialHtmlClass(themePref);

  return (
    <html
      lang={locale}
      dir={dir}
      className={htmlClass}
      suppressHydrationWarning
    >
      <head>
        <script dangerouslySetInnerHTML={{ __html: THEME_BOOTSTRAP_SCRIPT }} />
      </head>
      <body className="min-h-screen antialiased">
        <Providers locale={locale}>{children}</Providers>
      </body>
    </html>
  );
}
