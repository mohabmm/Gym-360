'use client';

import { useState } from 'react';
import { Plus } from 'lucide-react';
import { useSessionPackageTemplates } from '@/lib/hooks/useBilling';
import { usePackageText } from '@/lib/package-text';
import { AssignPackageModal, type SaleStart } from './AssignPackageModal';
import { PackagesTable } from './PackagesTable';
import { PackageTemplates } from './PackageTemplates';
import { PRIMARY } from './Fields';

/** Everything about packages: sell one, who has one and what they still owe, and the gym's prices. */
export function PackagesPanel({ start }: { start?: SaleStart }) {
  const t = usePackageText();
  const { data: templates = [] } = useSessionPackageTemplates();
  const [selling, setSelling] = useState(!!start);
  return (
    <div className="space-y-6">
      <button onClick={() => setSelling(true)} className={`inline-flex items-center gap-2 ${PRIMARY}`}>
        <Plus className="h-4 w-4" /> {t.sell}
      </button>
      <PackagesTable />
      <PackageTemplates templates={templates} />
      {selling && <AssignPackageModal start={start} onClose={() => setSelling(false)} />}
    </div>
  );
}
