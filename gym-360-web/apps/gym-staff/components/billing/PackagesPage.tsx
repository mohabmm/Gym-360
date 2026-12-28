'use client';

import { PageHeader } from '@gym360/ui';
import { usePackageText } from '@/lib/package-text';
import type { SaleStart } from './AssignPackageModal';
import { PackagesPanel } from './PackagesPanel';

export function PackagesPage({ start }: { start?: SaleStart }) {
  const t = usePackageText();
  return (
    <div className="space-y-6">
      <PageHeader title={t.title} description={t.description} />
      <PackagesPanel start={start} />
    </div>
  );
}
