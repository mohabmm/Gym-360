import { useState } from 'react';
import { pageOf } from '@/components/Pages';
import { peopleMatching } from '@/lib/find-people';
import { type ActivePackage, useActivePackages, useCancelledPackages, useOwedPackages } from './useBilling';
import { useMembers } from './useMembers';

export type Shown = 'active' | 'owed' | 'cancelled';

const PAGE_SIZE = 20;

/** The gym's running packages, everybody with money still to pay (also after the last session), or the cancelled ones. */
function useShownPackages(shown: Shown) {
  const active = useActivePackages();
  const owed = useOwedPackages(shown === 'owed');
  const cancelled = useCancelledPackages(shown === 'cancelled');
  return { active, owed, cancelled }[shown];
}

/** A package with who has it; their phone comes from the members' list, and is missing for who was removed. */
export interface PackageOf {
  name: string;
  phone?: string;
  pkg: ActivePackage;
}

/** The packages page's list: which packages, whose name or phone is looked for, and the page on screen. */
export function usePackagesList() {
  const [place, setPlace] = useState({ shown: 'active' as Shown, typed: '', page: 1 });
  const { data: packages = [], ...read } = useShownPackages(place.shown);
  const { data: members = [] } = useMembers();
  const phones = new Map(members.map((m) => [m.id, m.phone]));
  const all: PackageOf[] = packages.map((pkg) => ({ pkg, name: pkg.memberName, phone: phones.get(pkg.memberId) }));
  return {
    ...place,
    // Another list or another search starts again from its first page.
    go: (changed: Partial<typeof place>) => setPlace({ ...place, page: 1, ...changed }),
    read,
    packages,
    found: pageOf(peopleMatching(all, place.typed), { page: place.page, size: PAGE_SIZE }),
  };
}

export type PackagesList = ReturnType<typeof usePackagesList>;
