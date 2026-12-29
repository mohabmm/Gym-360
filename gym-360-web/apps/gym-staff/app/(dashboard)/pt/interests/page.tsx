'use client';

import Link from 'next/link';
import { toast } from 'sonner';
import { PageHeader, formatDateTime } from '@gym360/ui';
import { type PackageInterestLead, useDismissInterest, usePendingInterests } from '@/lib/hooks/usePt';
import { type PtText, usePtText } from '@/lib/pt-text';
import { ContactLinks } from '@/components/pt/ContactLinks';
import { PtList } from '@/components/pt/PtList';
import { PtActions, PtCell, PtPerson, PtRow } from '@/components/pt/PtTable';

function requestLabel(t: PtText, lead: PackageInterestLead): string {
  const what = lead.source === 'Renewal' ? t.sourceRenewal : t.sourceAfterTrial;
  if (lead.requestedSessions) return `${what} · ${t.wantsPackage(lead.requestedSessions, lead.requestedPackageName)}`;
  return lead.recommendedSessions ? `${what} · ${t.sessionsCount(lead.recommendedSessions)}` : what;
}

/** The sale, filled in with what they asked for. */
function saleLink(lead: PackageInterestLead) {
  const asked = { memberId: lead.memberId, trainerId: lead.trainerId, templateId: lead.requestedTemplateId ?? '' };
  return `/packages?${new URLSearchParams(asked)}`;
}

/** pt.package_interest — trainees who tapped "I'm interested"; the desk calls them and sells the package. */
export default function PackageInterestsPage() {
  const t = usePtText();
  const { data: leads = [], ...read } = usePendingInterests();
  const dismiss = useDismissInterest();

  function close(id: string) {
    if (!confirm(t.closeLeadConfirm)) return;
    dismiss.mutate(id, {
      onSuccess: () => toast.success(t.leadClosed),
      onError: () => toast.error(t.loadError),
    });
  }

  return (
    <div className="space-y-6">
      <PageHeader title={t.interestsTitle} description={t.interestsDescription} />
      <PtList read={read} items={leads} words={{ failed: t.loadError, empty: t.interestsEmpty }} head={[t.member, t.coach, t.request, t.requestedOn, '']}>
        {(lead) => (
          <PtRow key={lead.id}>
            <PtPerson name={<Link href={`/members/${lead.memberId}`} className="hover:underline">{lead.memberName}</Link>} phone={lead.memberPhone} />
            <PtCell>{lead.trainerName}</PtCell>
            <PtCell>{requestLabel(t, lead)}</PtCell>
            <PtCell>{formatDateTime(lead.createdAt)}</PtCell>
            <PtActions>
              <Link href={saleLink(lead)} className="text-sm font-medium text-primary hover:underline">{t.sell}</Link>
              <ContactLinks phone={lead.memberPhone} />
              <Link href={`/members/${lead.memberId}`} className="text-sm font-medium text-primary hover:underline">{t.openProfile}</Link>
              <button
                type="button"
                onClick={() => close(lead.id)}
                disabled={dismiss.isPending}
                className="text-sm text-muted-foreground hover:text-foreground disabled:opacity-50"
              >
                {t.closeLead}
              </button>
            </PtActions>
          </PtRow>
        )}
      </PtList>
    </div>
  );
}
