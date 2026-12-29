'use client';

import Link from 'next/link';
import { toast } from 'sonner';
import { PageHeader, formatDateTime } from '@gym360/ui';
import { type PackageInterestLead, useDismissInterest, usePendingInterests } from '@/lib/hooks/usePt';
import { type PtText, usePtText } from '@/lib/pt-text';
import { ContactLinks } from '@/components/pt/ContactLinks';
import { PtCell, PtState, PtTable } from '@/components/pt/PtTable';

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
  const { data: leads = [], isLoading, isLoadingError: isError } = usePendingInterests();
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
      {isLoading && <PtState text="…" />}
      {isError && <PtState text={t.loadError} />}
      {!isLoading && !isError && leads.length === 0 && <PtState text={t.interestsEmpty} />}
      {leads.length > 0 && (
        <PtTable head={[t.member, t.coach, t.request, t.requestedOn, '']}>
          {leads.map((lead) => (
            <tr key={lead.id}>
              <PtCell className="font-medium">
                <Link href={`/members/${lead.memberId}`} className="hover:underline">{lead.memberName}</Link>
                {lead.memberPhone && <span className="block text-xs text-muted-foreground" dir="ltr">{lead.memberPhone}</span>}
              </PtCell>
              <PtCell>{lead.trainerName}</PtCell>
              <PtCell>{requestLabel(t, lead)}</PtCell>
              <PtCell>{formatDateTime(lead.createdAt)}</PtCell>
              <PtCell className="text-end whitespace-nowrap space-x-3 rtl:space-x-reverse">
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
              </PtCell>
            </tr>
          ))}
        </PtTable>
      )}
    </div>
  );
}
