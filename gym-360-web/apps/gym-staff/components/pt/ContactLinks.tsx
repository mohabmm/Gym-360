'use client';

import { whatsAppUrl } from '@/lib/hooks/usePt';
import { usePtText } from '@/lib/pt-text';

const LINK = 'text-sm font-medium text-primary hover:underline';

/** Call and WhatsApp for somebody the desk should talk to; nothing without a phone. */
export function ContactLinks({ phone }: { phone?: string | null }) {
  const t = usePtText();
  if (!phone) return null;
  return (
    <>
      <a href={`tel:${phone}`} className={LINK}>{t.call}</a>
      <a href={whatsAppUrl(phone)} target="_blank" rel="noreferrer" className={LINK}>{t.whatsapp}</a>
    </>
  );
}
