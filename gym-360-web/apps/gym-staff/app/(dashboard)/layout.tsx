'use client';

import { type ReactNode } from 'react';
import { useRouter } from 'next/navigation';
import { getSession, signOut, useSession } from 'next-auth/react';
import { signOutFully } from '@gym360/ui/lib/sign-out';
import { SidebarNav, LocaleToggle, NewPasswordLink, ThemeToggle, GymSwitcher, getFeatureFlagService } from '@gym360/ui';
import { GymLogo, GymLogoCollapsed } from '@/components/GymLogo';
import { staffNavSections } from '@/components/StaffNav';
import { FeatureRouteGuard } from '@/components/FeatureRouteGuard';
import { useGymSwitch } from '@/lib/hooks/useGymSwitch';
import { useStaffFlags } from '@/lib/feature-flags';
import { usePtText } from '@/lib/pt-text';

/** Which gym is on screen, the person's password, the language and the theme. */
function TopBar({ gym }: { gym: ReturnType<typeof useGymSwitch> }) {
  const router = useRouter();
  return (
    <div className="sticky top-0 z-20 flex items-center justify-end gap-2 border-b border-border bg-background/80 px-6 py-3 backdrop-blur">
      {gym.gyms.length > 0 && <GymSwitcher gyms={gym.gyms} currentGymId={gym.gymId} onSwitch={gym.openAnother} className="mr-2" />}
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
  const navSections = staffNavSections(usePtText(), staffSubRole, isEnabled);

  const handleSignOut = async () => {
    getFeatureFlagService().clear();
    await signOutFully(() => signOut({ redirect: false }), () => getSession());
    router.push('/login');
  };

  return (
    <div className="flex min-h-screen">
      <SidebarNav
        sections={navSections}
        variant="staff"
        logo={<GymLogo gymName={gym.gymName} />}
        logoCollapsed={<GymLogoCollapsed gymName={gym.gymName} />}
        userName={session?.user?.name ?? 'Staff'}
        userRole={staffSubRole}
        onSignOut={handleSignOut}
      />
      <main className="flex-1 ml-[260px] transition-all duration-300">
        <TopBar gym={gym} />
        <div className="p-6 max-w-[1400px] mx-auto">
          <FeatureRouteGuard>{children}</FeatureRouteGuard>
        </div>
      </main>
    </div>
  );
}
