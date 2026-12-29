import { StatusBadge } from '@gym360/ui';
import { getInitials } from '@gym360/ui/lib/utils';
import { Shield } from 'lucide-react';
import type { StaffMember } from '@gym360/ui';
import { StaffLeaves } from '@/components/leaving/StaffLeaves';
import { GiveFirstPassword } from '@/components/login/GiveFirstPassword';
import { PtActions, PtCell, PtRow, PtState, PtTable } from '@/components/pt/PtTable';
import { mayLetGo } from '@/lib/leaving';
import { useStaffText } from '@/lib/staff-text';
import { mayGivePassword, type Giver } from '@/lib/staff-passwords';

const accountOf = (s: StaffMember) => ({ id: s.userId, name: `${s.firstName} ${s.lastName}`.trim(), email: s.email, phone: s.phone });

function StaffRow({ colleague, me }: { colleague: StaffMember; me: Giver }) {
  const account = accountOf(colleague);
  return (
    <PtRow>
      <PtCell className="font-medium">
        <div className="flex items-center gap-3">
          <div className="h-9 w-9 shrink-0 rounded-full bg-primary/10 flex items-center justify-center text-xs font-bold text-primary">{getInitials(account.name)}</div>
          <div>
            <p dir="auto">{account.name}</p>
            <p className="text-xs font-normal text-muted-foreground">{colleague.firstNameAr} {colleague.lastNameAr}</p>
          </div>
        </div>
      </PtCell>
      <PtCell><StatusBadge variant={colleague.staffSubRole} /></PtCell>
      <PtCell className="break-all"><bdi>{colleague.email}</bdi></PtCell>
      <PtCell className="whitespace-nowrap"><bdi dir="ltr">{colleague.phone}</bdi></PtCell>
      <PtCell><StatusBadge variant={colleague.status} dot /></PtCell>
      <PtActions>
        {mayGivePassword(me, colleague) && <GiveFirstPassword person={account} app="staff" />}
        {mayLetGo(me, colleague) && <StaffLeaves userId={colleague.userId} name={account.name} />}
      </PtActions>
    </PtRow>
  );
}

export function StaffTable({ staff, me }: { staff: StaffMember[]; me: Giver }) {
  const t = useStaffText();
  if (staff.length === 0) return <PtState text={t.empty} />;
  return (
    <PtTable head={[t.name, t.role, t.email, t.phone, t.status, '']}>
      {staff.map((colleague) => <StaffRow key={colleague.id} colleague={colleague} me={me} />)}
    </PtTable>
  );
}

/** What each job opens on the site, as it really is: the pages and the server follow the job, nothing else. */
export function WhoOpensWhat() {
  const t = useStaffText();
  return (
    <div className="rounded-xl border bg-card p-6 shadow-sm">
      <h3 className="text-sm font-semibold mb-4 flex items-center gap-2">
        <Shield className="h-4 w-4 text-primary" />
        {t.whoOpens}
      </h3>
      <dl className="space-y-3 text-sm">
        {[t.ownerOpens, t.managerOpens, t.receptionOpens].map(([job, opens]) => (
          <div key={job}>
            <dt className="font-medium">{job}</dt>
            <dd className="text-muted-foreground">{opens}</dd>
          </div>
        ))}
      </dl>
    </div>
  );
}
