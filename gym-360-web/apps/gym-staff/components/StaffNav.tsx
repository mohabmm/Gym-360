import type { ReactNode } from 'react';
import { isPathEnabled, type NavSection, type StaffSubRole } from '@gym360/ui';
import {
  LayoutDashboard, Users, Dumbbell, CalendarDays, BookOpen,
  CreditCard, Trophy, Megaphone, BarChart3, DoorOpen, UserCog, Settings,
  FileSpreadsheet, Lock, Gift, AlertTriangle, LineChart, ThumbsUp, ClipboardList, Award, Package, RotateCcw, Images,
} from 'lucide-react';
import { STAFF_ROUTE_FLAGS } from '@/lib/feature-flags';
import { isReceptionistPathAllowed } from '@/lib/receptionist-paths';
import type { PtText } from '@/lib/pt-text';
import type { SiteText } from '@/lib/site-text';

type MenuText = SiteText & Pick<PtText, 'navPt' | 'navPackages' | 'navInterests' | 'navTrials' | 'navFinished' | 'navReview' | 'navChallenge' | 'navDashboard' | 'navPlanTemplates'>;

const icon = (Icon: typeof Users): ReactNode => <Icon className="h-5 w-5" />;

function allSections(t: MenuText, subRole: StaffSubRole): NavSection[] {
  const canSeePtDashboard = subRole === 'owner' || subRole === 'manager';
  return [
    {
      label: t.main,
      items: [
        { label: t.dashboard, href: '/', icon: icon(LayoutDashboard) },
        { label: t.members, href: '/members', icon: icon(Users) },
        { label: t.trainers, href: '/trainers', icon: icon(Dumbbell) },
        { label: t.classes, href: '/classes', icon: icon(CalendarDays) },
        { label: t.exercises, href: '/exercises', icon: icon(BookOpen) },
      ],
    },
    {
      label: t.navPt,
      items: [
        { label: t.navPackages, href: '/packages', icon: icon(Package) },
        { label: t.navInterests, href: '/pt/interests', icon: icon(ThumbsUp) },
        { label: t.navTrials, href: '/pt/trials', icon: icon(Gift) },
        { label: t.navFinished, href: '/pt/finished', icon: icon(RotateCcw) },
        { label: t.navReview, href: '/pt/review', icon: icon(AlertTriangle) },
        { label: t.navChallenge, href: '/pt/challenge', icon: icon(Award) },
        ...(canSeePtDashboard ? [{ label: t.navDashboard, href: '/pt/dashboard', icon: icon(LineChart) }] : []),
        ...(canSeePtDashboard ? [{ label: t.stories, href: '/pt/stories', icon: icon(Images) }] : []),
        ...(canSeePtDashboard ? [{ label: t.navPlanTemplates, href: '/pt/plan-templates', icon: icon(ClipboardList) }] : []),
      ],
    },
    {
      label: t.management,
      items: [
        { label: t.messages, href: '/messages', icon: icon(Megaphone) },
        { label: t.billing, href: '/billing', icon: icon(CreditCard) },
        { label: t.subscription, href: '/subscription', icon: icon(CreditCard) },
        { label: t.gamification, href: '/gamification', icon: icon(Trophy) },
        { label: t.announcements, href: '/announcements', icon: icon(Megaphone) },
        { label: t.analytics, href: '/analytics', icon: icon(BarChart3) },
        { label: t.checkIns, href: '/check-ins', icon: icon(DoorOpen) },
      ],
    },
    {
      label: t.settings,
      items: [
        { label: t.staff, href: '/staff', icon: icon(UserCog) },
        { label: t.dataImport, href: '/data-import', icon: icon(FileSpreadsheet) },
        { label: t.kioskPin, href: '/kiosk-pin', icon: icon(Lock) },
        { label: t.settings, href: '/settings', icon: icon(Settings) },
      ],
    },
  ];
}

/** Pages this person may open: the desk is sent home from the manager's pages, so it is not offered them. */
export const mayOpen = (subRole: StaffSubRole, href: string) => subRole !== 'receptionist' || isReceptionistPathAllowed(href);

/** Sidebar sections with disabled features and other people's pages removed; sections left empty are dropped (no gaps). */
export function staffNavSections(t: MenuText, subRole: StaffSubRole, isEnabled: (key: string) => boolean): NavSection[] {
  return allSections(t, subRole)
    .map((section) => ({
      ...section,
      items: section.items.filter((item) => mayOpen(subRole, item.href) && isPathEnabled(item.href, STAFF_ROUTE_FLAGS, isEnabled)),
    }))
    .filter((section) => section.items.length > 0);
}
