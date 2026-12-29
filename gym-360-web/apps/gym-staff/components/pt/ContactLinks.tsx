'use client';

import { whatsAppLink } from '@gym360/ui';
import { usePtText } from '@/lib/pt-text';

const LINK = 'text-sm font-medium text-primary hover:underline';

/** Call and WhatsApp for somebody the desk should talk to; nothing without a phone. */
export function ContactLinks({ phone }: { phone?: string | null }) {
  const t = usePtText();
  if (!phone) return null;
  const chat = whatsAppLink(phone);
  return (
    <>
      <a href={`tel:${phone}`} className={LINK}>{t.call}</a>
      {chat && <a href={chat} target="_blank" rel="noreferrer" className={LINK}>{t.whatsapp}</a>}
    </>
  );
}
