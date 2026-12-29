'use client';

import { useState } from 'react';
import { PageHeader } from '@gym360/ui';
import { Plus } from 'lucide-react';
import { useStaff } from '@/lib/hooks/useStaff';
import { StaffTable, WhoOpensWhat } from '@/components/staff/StaffSections';
import { AddStaffModal } from '@/components/staff/AddStaffModal';
import { useStaffText } from '@/lib/staff-text';
import { useGymName } from '@/lib/hooks/query-helpers';
import { useSession } from 'next-auth/react';

export default function StaffPage() {
  const t = useStaffText();
  const gymName = useGymName();
  const { data: session } = useSession();
  const { data: gymStaff = [], isLoading } = useStaff();
  const [showAddStaff, setShowAddStaff] = useState(false);

  return (
    <div className="space-y-6">
      <PageHeader
        title={t.title}
        description={t.count(gymStaff.length, gymName)}
        actions={
          <button onClick={() => setShowAddStaff(true)} className="inline-flex items-center gap-2 rounded-lg bg-primary px-4 py-2 text-sm font-medium text-white hover:bg-primary/90">
            <Plus className="h-4 w-4" /> {t.add}
          </button>
        }
      />

      <div className="rounded-xl border bg-card shadow-sm overflow-x-auto">
        {isLoading ? (
          <div className="p-8 text-center text-sm text-muted-foreground">{t.loading}</div>
        ) : (
          <StaffTable staff={gymStaff} me={{ userId: session?.user?.id, staffSubRole: session?.user?.staffSubRole }} />
        )}
      </div>

      <WhoOpensWhat />

      <AddStaffModal open={showAddStaff} onClose={() => setShowAddStaff(false)} />
    </div>
  );
}
