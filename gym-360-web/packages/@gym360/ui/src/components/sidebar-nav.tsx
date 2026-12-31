'use client';

import { useEffect, useState, type ReactNode } from 'react';
import Link from 'next/link';
import { usePathname } from 'next/navigation';
import { stateText, uiText } from '../lib/ui-text';
import { cn, getInitials } from '../lib/utils';
import { LogOut, Menu, PanelLeftClose, PanelLeftOpen, X } from 'lucide-react';

export interface NavItem {
  label: string;
  href: string;
  icon: ReactNode;
  badge?: number;
}

export interface NavSection {
  label: string;
  items: NavItem[];
}

interface SidebarNavProps {
  sections: NavSection[];
  logo: ReactNode;
  logoCollapsed?: ReactNode;
  userName?: string;
  userRole?: string;
  onSignOut?: () => void;
  variant?: 'admin' | 'staff';
  className?: string;
  /** On a phone or a tablet the menu is a drawer: whether it is out, and how it is put away. */
  open: boolean;
  onClose: () => void;
}

type SidebarVariant = NonNullable<SidebarNavProps['variant']>;

/** Per-variant class names: admin = dark slate + emerald accent, staff = theme surface + brand red. */
const THEMES = {
  admin: {
    aside: 'bg-[#0F172A] border-slate-700/50 text-slate-300',
    divider: 'border-slate-700/50',
    toggle: 'hover:bg-slate-700/50 text-slate-400 hover:text-slate-200',
    sectionLabel: 'text-slate-500',
    activeRow: cn('bg-emerald-500/10', 'text-white'),
    idleRow: 'text-slate-400 hover:text-slate-200 hover:bg-slate-700/30',
    activeBorder: 'bg-emerald-500',
    activeIcon: 'text-emerald-500',
    badge: 'bg-emerald-500',
    avatar: 'bg-emerald-500/20 text-emerald-400',
    userName: 'text-white',
    userRole: 'text-slate-400',
    signOut: 'text-slate-500 hover:text-red-400 hover:bg-slate-700/50',
  },
  staff: {
    aside: 'bg-background border-border text-muted-foreground',
    divider: 'border-border',
    toggle: 'hover:bg-accent text-muted-foreground hover:text-foreground',
    sectionLabel: 'text-muted-foreground',
    activeRow: cn('bg-[#C41E3A]/10', 'text-foreground'),
    idleRow: 'text-muted-foreground hover:text-foreground hover:bg-accent',
    activeBorder: 'bg-[#C41E3A]',
    activeIcon: 'text-[#C41E3A]',
    badge: 'bg-[#C41E3A]',
    avatar: 'bg-[#C41E3A]/10 text-[#C41E3A]',
    userName: 'text-foreground',
    userRole: 'text-muted-foreground',
    signOut: 'text-muted-foreground hover:text-destructive hover:bg-accent',
  },
} satisfies Record<SidebarVariant, Record<string, string>>;

type SidebarTheme = (typeof THEMES)[SidebarVariant];

const leadsTo = (pathname: string, href: string) => pathname === href || (href !== '/' && pathname.startsWith(`${href}/`));

/** The one menu line to light up: of "Gyms" and "Gym Onboarding", the longer address wins. */
export function activeHref(pathname: string, sections: NavSection[]): string | undefined {
  const fits = sections.flatMap((s) => s.items).map((i) => i.href).filter((href) => leadsTo(pathname, href));
  return fits.sort((a, b) => b.length - a.length)[0];
}

function hasBadge(item: NavItem): boolean {
  return item.badge !== undefined && item.badge > 0;
}

interface NavLinkProps {
  item: NavItem;
  active: boolean;
  collapsed: boolean;
  theme: SidebarTheme;
}

function NavLink({ item, active, collapsed, theme }: NavLinkProps) {
  const showBadge = hasBadge(item);
  return (
    <Link
      href={item.href}
      className={cn(
        'flex items-center gap-3 px-3 py-2.5 rounded-lg text-sm font-medium transition-all relative group',
        active ? theme.activeRow : theme.idleRow
      )}
    >
      {active && (
        <div
          className={cn(
            'absolute start-0 top-1/2 -translate-y-1/2 w-[3px] h-5 rounded-e-full',
            theme.activeBorder
          )}
        />
      )}
      <span className={cn('shrink-0', active && theme.activeIcon)}>
        {item.icon}
      </span>
      {!collapsed && (
        <>
          <span className="flex-1 truncate">{item.label}</span>
          {showBadge && (
            <span
              className={cn(
                'text-[10px] font-bold text-white px-1.5 py-0.5 rounded-full min-w-[18px] text-center',
                theme.badge
              )}
            >
              {item.badge}
            </span>
          )}
        </>
      )}
      {collapsed && showBadge && (
        <span
          className={cn(
            'absolute -top-1 -end-1 text-[9px] font-bold text-white w-4 h-4 rounded-full flex items-center justify-center',
            theme.badge
          )}
        >
          {item.badge}
        </span>
      )}
    </Link>
  );
}

interface NavSectionsProps {
  sections: NavSection[];
  collapsed: boolean;
  theme: SidebarTheme;
}

function NavSections({ sections, collapsed, theme }: NavSectionsProps) {
  const active = activeHref(usePathname() ?? '', sections);
  return (
    <nav className="flex-1 overflow-y-auto py-4 px-2">
      {sections.map((section) => (
        <div key={section.label} className="mb-6">
          {!collapsed && (
            <p
              className={cn(
                'text-[10px] font-semibold uppercase tracking-wider px-3 mb-2',
                theme.sectionLabel
              )}
            >
              {section.label}
            </p>
          )}
          <div className="space-y-0.5">
            {section.items.map((item) => (
              <NavLink
                key={item.href}
                item={item}
                active={item.href === active}
                collapsed={collapsed}
                theme={theme}
              />
            ))}
          </div>
        </div>
      ))}
    </nav>
  );
}

interface UserBlockProps {
  userName: string;
  userRole?: string;
  onSignOut?: () => void;
  collapsed: boolean;
  theme: SidebarTheme;
}

function UserDetails({ userName, userRole, onSignOut, theme }: Omit<UserBlockProps, 'collapsed'>) {
  const t = uiText.use();
  return (
    <>
      <div className="flex-1 min-w-0">
        <p className={cn('text-sm font-medium truncate', theme.userName)}>
          {userName}
        </p>
        {userRole && (
          <p className={cn('text-xs truncate capitalize', theme.userRole)}>
            {stateText(userRole, t)}
          </p>
        )}
      </div>
      {onSignOut && (
        <button onClick={onSignOut} aria-label={t.signOut} className={cn('p-1.5 rounded-lg transition-colors', theme.signOut)}>
          <LogOut className="h-4 w-4" />
        </button>
      )}
    </>
  );
}

function UserBlock({ collapsed, ...details }: UserBlockProps) {
  return (
    <div className="flex items-center gap-3">
      <div className={cn('h-9 w-9 rounded-full flex items-center justify-center text-xs font-bold shrink-0', details.theme.avatar)}>
        {getInitials(details.userName)}
      </div>
      {!collapsed && <UserDetails {...details} />}
    </div>
  );
}

/** Puts the drawer away once it did its work: another page is open, or Escape was pressed. */
function useDrawer(open: boolean, onClose: () => void) {
  const pathname = usePathname();
  useEffect(() => {
    onClose();
    // Only when the page changes.
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [pathname]);
  useEffect(() => {
    if (!open) return;
    const onKey = (event: KeyboardEvent) => {
      if (event.key === 'Escape') onClose();
    };
    document.addEventListener('keydown', onKey);
    return () => document.removeEventListener('keydown', onKey);
  }, [open, onClose]);
}

const ICON_BUTTON = 'ms-auto p-1.5 rounded-lg transition-colors';

/** Out of sight, and out of the way of the Tab key, until it is asked for; from 1024 on it stands beside the page. */
const DRAWER = {
  shut: 'invisible ltr:-translate-x-full rtl:translate-x-full lg:visible lg:ltr:translate-x-0 lg:rtl:translate-x-0',
  out: 'visible translate-x-0 shadow-2xl lg:shadow-none',
};

/** The button of a small screen that opens the menu; it stands in the page's top bar. */
export function MenuButton({ onClick }: { onClick: () => void }) {
  const t = uiText.use();
  return (
    <button type="button" onClick={onClick} aria-label={t.openMenu} className="me-auto rounded-lg p-2 hover:bg-accent lg:hidden">
      <Menu className="h-5 w-5" />
    </button>
  );
}

function MenuToggles({ narrow, setNarrow, onClose, theme }: { narrow: boolean; setNarrow: (narrow: boolean) => void; onClose: () => void; theme: SidebarTheme }) {
  const t = uiText.use();
  return (
    <>
      <button type="button" onClick={onClose} aria-label={t.closeMenu} className={cn(ICON_BUTTON, 'lg:hidden', theme.toggle)}>
        <X className="h-4 w-4" />
      </button>
      <button type="button" onClick={() => setNarrow(!narrow)} aria-label={narrow ? t.wideMenu : t.narrowMenu} className={cn(ICON_BUTTON, 'hidden lg:block', theme.toggle)}>
        {narrow ? <PanelLeftOpen className="h-4 w-4 rtl:rotate-180" /> : <PanelLeftClose className="h-4 w-4 rtl:rotate-180" />}
      </button>
    </>
  );
}

/** The menu: beside the page on a computer, where it can be made narrow; a drawer over the page on anything smaller. */
export function SidebarNav({
  sections,
  logo,
  logoCollapsed,
  userName,
  userRole,
  onSignOut,
  variant = 'admin',
  className,
  open,
  onClose,
}: SidebarNavProps) {
  const [narrow, setNarrow] = useState(false);
  const theme = THEMES[variant];
  // The drawer is always as wide as its words.
  const collapsed = narrow && !open;
  useDrawer(open, onClose);

  return (
    <>
      {open && <div className="fixed inset-0 z-30 bg-black/50 lg:hidden" onClick={onClose} />}
      <aside
        className={cn(
          'fixed inset-y-0 start-0 z-40 flex w-[260px] max-w-[85vw] flex-col border-e transition-all duration-300 lg:sticky lg:top-[var(--net-line,0px)] lg:z-30 lg:h-[calc(100vh-var(--net-line,0px))] lg:shrink-0',
          theme.aside,
          open ? DRAWER.out : DRAWER.shut,
          collapsed && 'lg:w-[72px]',
          className
        )}
      >
        <div className={cn('flex items-center gap-3 px-4 h-16 border-b shrink-0', theme.divider)}>
          {collapsed ? (logoCollapsed ?? logo) : logo}
          <MenuToggles narrow={narrow} setNarrow={setNarrow} onClose={onClose} theme={theme} />
        </div>

        <NavSections sections={sections} collapsed={collapsed} theme={theme} />

        <div className={cn('border-t p-3 shrink-0', theme.divider)}>
          {userName && (
            <UserBlock userName={userName} userRole={userRole} onSignOut={onSignOut} collapsed={collapsed} theme={theme} />
          )}
        </div>
      </aside>
    </>
  );
}
