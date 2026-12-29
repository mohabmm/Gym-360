import { StatusBadge } from '@gym360/ui';
import { Shield } from 'lucide-react';
import type { StaffMember } from '@gym360/ui';
import { StaffLeaves } from '@/components/leaving/StaffLeaves';
import { GiveFirstPassword } from '@/components/login/GiveFirstPassword';
import { mayLetGo } from '@/lib/leaving';
import { useStaffText } from '@/lib/staff-text';
import { mayGivePassword, type Giver } from '@/lib/staff-passwords';

const accountOf = (s: StaffMember) => ({ id: s.userId, name: `${s.firstName} ${s.lastName}`.trim(), email: s.email, phone: s.phone });

export function StaffTable({ staff: gymStaff, me }: { staff: StaffMember[]; me: Giver }) {
  const t = useStaffText();
  return (
    <table className="w-full text-sm">
      <thead>
        <tr className="border-b bg-muted/50">
          <th className="text-start py-2.5 px-4 font-semibold text-muted-foreground">{t.name}</th>
          <th className="text-start py-2.5 px-4 font-semibold text-muted-foreground">{t.role}</th>
          <th className="text-start py-2.5 px-4 font-semibold text-muted-foreground">{t.email}</th>
          <th className="text-start py-2.5 px-4 font-semibold text-muted-foreground">{t.phone}</th>
          <th className="text-start py-2.5 px-4 font-semibold text-muted-foreground">{t.status}</th>
          <th className="py-2.5 px-4"><span className="sr-only">{t.password}</span></th>
        </tr>
      </thead>
      <tbody>
        {gymStaff.length === 0 && <tr><td colSpan={6} className="py-8 text-center text-muted-foreground">{t.empty}</td></tr>}
        {gymStaff.map((staff) => (
          <tr key={staff.id} className="border-b last:border-0 hover:bg-muted/50">
            <td className="py-3 px-4">
              <div className="flex items-center gap-3">
                <div className="h-9 w-9 rounded-full bg-primary/10 flex items-center justify-center text-xs font-bold text-primary">
                  {staff.firstName?.[0]}{staff.lastName?.[0]}
                </div>
                <div>
                  <p className="font-medium">{staff.firstName} {staff.lastName}</p>
                  <p className="text-xs text-muted-foreground">{staff.firstNameAr} {staff.lastNameAr}</p>
                </div>
              </div>
            </td>
            <td className="py-3 px-4"><StatusBadge variant={staff.staffSubRole} /></td>
            <td className="py-3 px-4"><bdi>{staff.email}</bdi></td>
            <td className="py-3 px-4 whitespace-nowrap"><bdi dir="ltr">{staff.phone}</bdi></td>
            <td className="py-3 px-4"><StatusBadge variant={staff.status} dot /></td>
            <td className="py-3 px-4 text-end">
              <div className="flex flex-wrap justify-end gap-2">
                {mayGivePassword(me, staff) && <GiveFirstPassword person={accountOf(staff)} app="staff" />}
                {mayLetGo(me, staff) && <StaffLeaves userId={staff.userId} name={accountOf(staff).name} />}
              </div>
            </td>
          </tr>
        ))}
      </tbody>
    </table>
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
