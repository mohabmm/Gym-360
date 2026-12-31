'use client';

import { useState, type ReactNode } from 'react';
import { useRouter } from 'next/navigation';
import { getSession, signOut, useSession } from 'next-auth/react';
import { signOutFully } from '@gym360/ui/lib/sign-out';
import { MenuButton, SidebarNav, LocaleToggle, NewPasswordLink, ThemeToggle, GymSwitcher, getFeatureFlagService } from '@gym360/ui';
import { GymLogo, GymLogoCollapsed } from '@/components/GymLogo';
import { staffNavSections } from '@/components/StaffNav';
import { FeatureRouteGuard } from '@/components/FeatureRouteGuard';
import { WhileGymRuns } from '@/components/SuspendedGym';
import { useGymSwitch } from '@/lib/hooks/useGymSwitch';
import { useStaffFlags } from '@/lib/feature-flags';
import { usePtText } from '@/lib/pt-text';
import { useSiteText } from '@/lib/site-text';

/** The menu's button on a small screen, which gym is on screen, the person's password, the language and the theme. */
function TopBar({ gym, onMenu }: { gym: ReturnType<typeof useGymSwitch>; onMenu: () => void }) {
  const router = useRouter();
  return (
    <div className="sticky top-[var(--net-line,0px)] z-20 flex items-center justify-end gap-2 border-b border-border bg-background/80 px-3 py-3 backdrop-blur sm:px-6">
      <MenuButton onClick={onMenu} />
      {gym.gyms.length > 0 && <GymSwitcher gyms={gym.gyms} currentGymId={gym.gymId} onSwitch={gym.openAnother} className="me-2" />}
      <NewPasswordLink />
      <LocaleToggle onAfterChange={() => router.refresh()} />
      <ThemeToggle />
    </div>
  );
}

export default function DashboardLayout({ children }: { children: ReactNode }) {
  const router = useRouter();
  const { data: session } = useSession();
  const gym = useGymSwitch();
  const { isEnabled } = useStaffFlags();
  const staffSubRole = session?.user?.staffSubRole ?? 'receptionist';
  const t = useSiteText();
  const pt = usePtText();
  const [menuOpen, setMenuOpen] = useState(false);
  const navSections = staffNavSections({ ...t, ...pt }, staffSubRole, isEnabled);

  const handleSignOut = async () => {
    getFeatureFlagService().clear();
    await signOutFully(() => signOut({ redirect: false }), () => getSession());
    // A full load: nothing the last person read stays in the tab, also behind the Back button.
    window.location.replace('/login');
  };

  return (
    <div className="flex min-h-screen">
      <SidebarNav
        sections={navSections}
        variant="staff"
        logo={<GymLogo gymName={gym.gymName} />}
        logoCollapsed={<GymLogoCollapsed gymName={gym.gymName} />}
        userName={session?.user?.name ?? t.someone}
        userRole={staffSubRole}
        onSignOut={handleSignOut}
        open={menuOpen}
        onClose={() => setMenuOpen(false)}
      />
      <main className="min-w-0 flex-1">
        <TopBar gym={gym} onMenu={() => setMenuOpen(true)} />
        <div className="p-4 sm:p-6 max-w-[1400px] mx-auto">
          <WhileGymRuns gymName={gym.gymName}>
            <FeatureRouteGuard>{children}</FeatureRouteGuard>
          </WhileGymRuns>
        </div>
      </main>
    </div>
  );
}
