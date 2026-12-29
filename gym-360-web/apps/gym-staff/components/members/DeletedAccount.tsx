import Link from 'next/link';
import type { MemberListItem } from '@gym360/ui';
import { UserX } from 'lucide-react';
import { cameBack } from '@/lib/deleted-account';
import { useMemberText } from '@/lib/members-text';

/** Beside a name in a list. */
export function DeletedMark() {
  const t = useMemberText();
  return <span className="inline-block rounded-full bg-gray-200 px-2 py-0.5 text-xs font-medium text-gray-700 dark:bg-gray-700 dark:text-gray-300">{t.accountDeleted}</span>;
}

/** On their page: why nothing can be sold to them, what is still to settle, and how they come back. */
export function DeletedAccountCard({ member }: { member: MemberListItem }) {
  const t = useMemberText();
  const isBack = cameBack(member);
  return (
    <div role="status" className="rounded-xl border border-amber-300 bg-amber-50 p-4 text-sm text-amber-900 dark:border-amber-800 dark:bg-amber-950 dark:text-amber-200">
      <p className="flex items-center gap-2 font-semibold"><UserX className="h-4 w-4" /> {t.accountDeleted}</p>
      <p className="mt-1">{isBack ? t.cameBack : t.howToComeBack}</p>
      <p className="mt-1">{t.settleFirst}</p>
      {!isBack && (
        <Link href={`/members?again=${member.id}`} className="mt-3 inline-block rounded-lg border border-amber-400 px-3 py-2 font-medium hover:bg-amber-100 dark:hover:bg-amber-900">
          {t.newAccount}
        </Link>
      )}
    </div>
  );
}
