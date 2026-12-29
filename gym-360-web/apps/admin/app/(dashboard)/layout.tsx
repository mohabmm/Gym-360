'use client';

import { useState, type ReactNode } from 'react';
import { useRouter } from 'next/navigation';
import { MenuButton, SidebarNav, type NavSection, LocaleToggle, NewPasswordLink, ThemeToggle } from '@gym360/ui';
import Image from 'next/image';
import {
  LayoutDashboard, Building2, Users, CreditCard, Layers, BarChart3, TrendingDown,
  BookOpen, Settings, UserPlus, FileBarChart, ToggleRight,
} from 'lucide-react';
import { BackupBanner } from '@/components/backup-banner';
import { useFlagsText } from '@/lib/feature-flags-text';
import { canOpen } from '@/lib/page-access';
import { usePendingGyms } from '@/lib/hooks';
import { signOutFully } from '@gym360/ui/lib/sign-out';
import { getSession, signOut, useSession } from 'next-auth/react';

/** Every page of the site, by section. */
function buildNav(pendingCount: number, flagsLabel: string): NavSection[] {
  return [
    {
      label: 'Main',
      items: [
        { label: 'Dashboard', href: '/', icon: <LayoutDashboard className="h-4 w-4" /> },
        { label: 'Gyms', href: '/gyms', icon: <Building2 className="h-4 w-4" /> },
        { label: 'Gym Onboarding', href: '/gyms/onboarding', icon: <UserPlus className="h-4 w-4" />, badge: pendingCount || undefined },
        { label: 'Users', href: '/users', icon: <Users className="h-4 w-4" /> },
        { label: 'Subscriptions', href: '/subscriptions', icon: <CreditCard className="h-4 w-4" /> },
        { label: 'Plans & Features', href: '/plans', icon: <Layers className="h-4 w-4" /> },
        { label: flagsLabel, href: '/feature-flags', icon: <ToggleRight className="h-4 w-4" /> },
      ],
    },
    {
      label: 'Analytics',
      items: [
        { label: 'Platform Analytics', href: '/analytics', icon: <BarChart3 className="h-4 w-4" /> },
        { label: 'Churn Analytics', href: '/analytics/churn', icon: <TrendingDown className="h-4 w-4" /> },
      ],
    },
    {
      label: 'Operations',
      items: [
        { label: 'Content', href: '/content', icon: <BookOpen className="h-4 w-4" /> },
        { label: 'Reports', href: '/reports', icon: <FileBarChart className="h-4 w-4" /> },
        { label: 'Settings', href: '/settings', icon: <Settings className="h-4 w-4" /> },
      ],
    },
  ];
}

function Logo() {
  return (
    <div className="flex items-center gap-2">
      <Image src="/logo.svg" alt="Gym 360" width={28} height={28} priority className="h-7 w-7 shrink-0" />
      <div className="flex items-center gap-2">
        <span className="font-heading font-bold text-white">Gym 360</span>
        <span className="text-[10px] font-medium bg-emerald-500/20 text-emerald-400 px-1.5 py-0.5 rounded">
          Admin
        </span>
      </div>
    </div>
  );
}

/** A full load of the sign-in page, so nothing the last person read stays in the tab. */
async function leave() {
  await signOutFully(() => signOut({ redirect: false }), () => getSession());
  window.location.replace('/login');
}

export default function DashboardLayout({ children }: { children: ReactNode }) {
  const router = useRouter();
  const { data: pendingData } = usePendingGyms();
  const { data: session } = useSession();
  const { t: flagsText } = useFlagsText();
  const user = session?.user;
  const [menuOpen, setMenuOpen] = useState(false);
  const adminRole = user?.adminRole ?? 'analyst';
  const navSections = buildNav(pendingData?.data.length ?? 0, flagsText.navLabel)
    .map((section) => ({ ...section, items: section.items.filter((item) => canOpen(adminRole, item.href)) }))
    .filter((section) => section.items.length > 0);

  return (
    <div className="flex min-h-screen">
      <SidebarNav
        sections={navSections}
        variant="admin"
        logo={<Logo />}
        logoCollapsed={<Image src="/logo.svg" alt="Gym 360" width={28} height={28} priority className="h-7 w-7" />}
        userName={user?.name}
        userRole={user?.adminRole}
        onSignOut={() => {
          void leave();
        }}
        open={menuOpen}
        onClose={() => setMenuOpen(false)}
      />
      <main className="min-w-0 flex-1">
        <div className="sticky top-0 z-20 flex items-center justify-end gap-2 border-b border-border bg-background/80 px-3 py-3 backdrop-blur sm:px-6">
          <MenuButton onClick={() => setMenuOpen(true)} />
          <NewPasswordLink />
          <LocaleToggle onAfterChange={() => router.refresh()} />
          <ThemeToggle />
        </div>
        <div className="p-4 sm:p-6">
          {adminRole === 'super_admin' && <BackupBanner />}
          {children}
        </div>
      </main>
    </div>
  );
}
