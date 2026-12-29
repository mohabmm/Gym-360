import type { Count, Money, Name } from '@gym360/ui/lib/said';
import { words } from '@gym360/ui/lib/words';
import { arSessions, enSessions } from '@/lib/members-text';

/** The window on a member's page that sells them sessions with a coach. */
export const saleWords = words(
  {
    title: 'Sell sessions',
    trainer: 'Trainer',
    pickTrainer: 'Select a trainer…',
    noTrainers: 'No trainers approved at this gym yet.',
    needsTrainer: 'Pick a trainer first.',
    what: 'Package',
    offer: (name: Name, sessions: Count, price: Money) => `${name} — ${enSessions(sessions)}, ${price}`,
    otherNumber: 'Another number of sessions',
    freeTrial: 'Free trial',
    asked: (what: Name) => `Asked for: ${what}`,
    sessions: 'Sessions',
    badSessions: (most: Count) => `Sessions must be a whole number from 1 to ${most}.`,
    trialHint: 'One free trial per member (1–20 sessions). The coach and desk are alerted at the last session.',
    price: 'Total price (EGP)',
    pricePlaceholder: '0 (no payment)',
    badPrice: 'Price must be a non-negative number.',
    method: 'Payment method',
    priceHint: 'The price of all the sessions together. Leave it empty to give them free.',
    moneyHint: 'With a payment method the money is written down with the sale; “Not paid yet” lists the package as owed.',
    sell: 'Sell',
    give: 'Give the trial',
    selling: 'Saving…',
    sold: (n: Count) => `Sold: ${enSessions(n)}.`,
    given: (n: Count) => `Free trial given: ${enSessions(n)}.`,
    failed: 'The sale did not go through. Try again.',
  },
  {
    title: 'بيع حصص',
    trainer: 'المدرب',
    pickTrainer: 'اختار المدرب…',
    noTrainers: 'لسه مفيش مدربين في الجيم.',
    needsTrainer: 'اختار المدرب الأول.',
    what: 'الباقة',
    offer: (name: Name, sessions: Count, price: Money) => `${name} — ${arSessions(sessions)}، ${price}`,
    otherNumber: 'عدد حصص تاني',
    freeTrial: 'حصص تجريبية مجانية',
    asked: (what: Name) => `الطلب: ${what}`,
    sessions: 'عدد الحصص',
    badSessions: (most: Count) => `عدد الحصص رقم صحيح من 1 لـ ${most}.`,
    trialHint: 'تجربة مجانية مرة واحدة لكل عضو (من حصة لـ 20 حصة). عند آخر حصة بيوصل تنبيه للمدرب والاستقبال.',
    price: 'السعر كله (جنيه)',
    pricePlaceholder: '0 (من غير فلوس)',
    badPrice: 'اكتب السعر رقم من غير سالب.',
    method: 'طريقة الدفع',
    priceHint: 'سعر الحصص كلها مع بعض. سيبه فاضي لو الحصص مجانية.',
    moneyHint: 'مع طريقة الدفع الفلوس بتتسجل مع البيع، و«لسه ما اتدفعش» بيحط الباقة في «عليهم فلوس».',
    sell: 'بيع',
    give: 'ابدأ التجربة',
    selling: 'بيتسجّل…',
    sold: (n: Count) => `تم البيع: ${arSessions(n)}.`,
    given: (n: Count) => `بدأت التجربة المجانية: ${arSessions(n)}.`,
    failed: 'البيع ما تمّش. جرّب تاني.',
  },
);

export type SaleText = typeof saleWords.en;
export const useSaleText = saleWords.use;
