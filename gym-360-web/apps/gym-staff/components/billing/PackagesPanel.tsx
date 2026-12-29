'use client';

import { useState } from 'react';
import { usePathname, useRouter } from 'next/navigation';
import { Plus } from 'lucide-react';
import { useSessionPackageTemplates } from '@/lib/hooks/useBilling';
import { usePackageText } from '@/lib/package-text';
import { AssignPackageModal, type SaleStart } from './AssignPackageModal';
import { PackagesTable } from './PackagesTable';
import { PackageTemplates } from './PackageTemplates';
import { PRIMARY } from './Fields';

/** The open sale. One that a request filled in is in the address too: once done or closed it leaves both, so a reload does not sell again. */
export function useSaleWindow(start: SaleStart | undefined) {
  const router = useRouter();
  const pathname = usePathname();
  const [sale, setSale] = useState(start);
  const close = () => {
    setSale(undefined);
    if (start) router.replace(pathname, { scroll: false });
  };
  return { sale, open: () => setSale({}), close };
}

/** Everything about packages: sell one, who has one and what they still owe, and the gym's prices. */
export function PackagesPanel({ start }: { start?: SaleStart }) {
  const t = usePackageText();
  const { data: templates } = useSessionPackageTemplates();
  const { sale, open, close } = useSaleWindow(start);
  return (
    <div className="space-y-6">
      {templates?.length === 0 && <p className="rounded-xl border bg-card p-4 text-sm shadow-sm">{t.pricesFirst}</p>}
      <button onClick={open} className={`inline-flex items-center gap-2 ${PRIMARY}`}>
        <Plus className="h-4 w-4" /> {t.sell}
      </button>
      <PackagesTable />
      <PackageTemplates templates={templates ?? []} />
      {sale && <AssignPackageModal start={sale} onClose={close} />}
    </div>
  );
}
