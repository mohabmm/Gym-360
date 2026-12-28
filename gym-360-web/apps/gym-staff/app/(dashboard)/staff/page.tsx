'use client';

import { useState } from 'react';
import { PageHeader } from '@gym360/ui';
import { Plus } from 'lucide-react';
import { useStaff } from '@/lib/hooks/useStaff';
import { StaffTable, PermissionMatrix } from '@/components/staff/StaffSections';
import { AddStaffModal } from '@/components/staff/AddStaffModal';
import { useGymName } from '@/lib/hooks/query-helpers';
import { useSession } from 'next-auth/react';

export default function StaffPage() {
  const gymName = useGymName();
  const { data: session } = useSession();
  const { data: gymStaff = [], isLoading } = useStaff();
  const [showAddStaff, setShowAddStaff] = useState(false);

  return (
    <div className="space-y-6">
      <PageHeader
        title="Staff"
        description={`${gymStaff.length} staff members at ${gymName}`}
        actions={
          <button onClick={() => setShowAddStaff(true)} className="inline-flex items-center gap-2 rounded-lg bg-primary px-4 py-2 text-sm font-medium text-white hover:bg-primary/90">
            <Plus className="h-4 w-4" /> Add Staff
          </button>
        }
      />

      {/* Staff Table */}
      <div className="rounded-xl border bg-card shadow-sm overflow-hidden">
        {isLoading ? (
          <div className="p-8 text-center text-sm text-muted-foreground">Loading staff...</div>
        ) : (
          <StaffTable staff={gymStaff} me={{ userId: session?.user?.id, staffSubRole: session?.user?.staffSubRole }} />
        )}
      </div>

      {/* Permission Matrix */}
      <PermissionMatrix staff={gymStaff} />

      <AddStaffModal open={showAddStaff} onClose={() => setShowAddStaff(false)} />
    </div>
  );
}
