import type { SaleStart } from '@/components/billing/AssignPackageModal';
import { PackagesPage } from '@/components/billing/PackagesPage';

/** pt.packages: selling packages and their money. A link from a request to buy names who, with whom and what. */
export default function Page({ searchParams }: { searchParams: SaleStart }) {
  const { memberId, trainerId, templateId } = searchParams;
  return <PackagesPage start={memberId ? { memberId, trainerId, templateId } : undefined} />;
}
