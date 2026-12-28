import { apiGet, GYMS as GYMS_ENDPOINTS, mapOperatingHours, toIsoDay, type DaySchedule, type OperatingHourDto } from '@gym360/ui';

/** What the server can do about repeated no-shows (its NoshowAction enum). */
export const NOSHOW_ACTIONS = [
  { value: 'FlagOnly', label: 'Flag only' },
  { value: 'NotifyTrainer', label: 'Notify the coach' },
  { value: 'SuspendBooking', label: 'Suspend booking' },
] as const;
export type SectionType = 'Mens' | 'Womens' | 'Mixed';

export const SECTION_NAMES: Record<SectionType, string> = { Mens: "Men's Floor", Womens: "Women's Floor", Mixed: 'Mixed Floor' };
/** What a gym that never saved its sections starts from. */
export const DEFAULT_SECTIONS: Record<SectionType, boolean> = { Mens: true, Womens: true, Mixed: false };

/** Opening hours of one weekday, as the API sends and takes them. */
export type SpecialDay = { dayOfWeek: string; openTime: string; closeTime: string; isClosed: boolean };

export type SeasonalOverride = {
  id: string;
  name: string;
  startDate: string;
  endDate: string;
  isActive: boolean;
  /** Set by the gym. Not shown here, but saving replaces the whole list: leaving them out wipes them. */
  daySchedules: SpecialDay[];
};

export type SessionPolicy = {
  cancellationWindowHours: number;
  noshowThreshold: number;
  noshowWindowDays: number;
  noshowAction: string;
};

/** The rules a gym follows until it saves its own (the server's own defaults). */
export const DEFAULT_POLICY: SessionPolicy = { cancellationWindowHours: 24, noshowThreshold: 3, noshowWindowDays: 30, noshowAction: 'FlagOnly' };

/** A one-day period starting today, for the admin to rename and stretch. */
export function newSeasonalOverride(today: Date): SeasonalOverride {
  const day = toIsoDay(today);
  return { id: crypto.randomUUID(), name: 'New Override', startDate: day, endDate: day, isActive: true, daySchedules: [] };
}

export const sameOverrides = (a: SeasonalOverride[], b: SeasonalOverride[]) => JSON.stringify(a) === JSON.stringify(b);

type SectionDto = { id: string; sectionType: string; name: string | null; isActive: boolean };

const isSectionType = (v: string): v is SectionType => v in SECTION_NAMES;

/** Active section flags; `null` when the gym has no sections saved. */
export function mapSections(data: SectionDto[] | undefined | null): Record<SectionType, boolean> | null {
  const rows = data ?? [];
  if (!rows.length) return null;
  const next: Record<SectionType, boolean> = { Mens: false, Womens: false, Mixed: false };
  for (const s of rows) {
    if (s.isActive && isSectionType(s.sectionType)) next[s.sectionType] = true;
  }
  return next;
}

/** Only what a save sends back. */
export const mapSeasonal = (data: SeasonalOverride[] | undefined | null): SeasonalOverride[] =>
  (data ?? []).map(({ id, name, startDate, endDate, isActive, daySchedules }) => ({ id, name, startDate, endDate, isActive, daySchedules }));

export type LoadedGymSettings = {
  hours: DaySchedule[] | null;
  policy: SessionPolicy | null | undefined;
  sections: Record<SectionType, boolean> | null;
  seasonal: SeasonalOverride[];
};

export async function fetchGymSettings(gymId: string): Promise<LoadedGymSettings> {
  const [hoursRes, policyRes, sectionsRes, seasonalRes] = await Promise.all([
    apiGet<OperatingHourDto[]>(GYMS_ENDPOINTS.OPERATING_HOURS(gymId)),
    apiGet<SessionPolicy>(GYMS_ENDPOINTS.SESSION_POLICY(gymId)),
    apiGet<SectionDto[]>(GYMS_ENDPOINTS.SECTIONS(gymId)),
    apiGet<SeasonalOverride[]>(GYMS_ENDPOINTS.SEASONAL_HOURS(gymId)),
  ]);
  return {
    hours: mapOperatingHours(hoursRes.data),
    policy: policyRes.data,
    sections: mapSections(sectionsRes.data),
    seasonal: mapSeasonal(seasonalRes.data),
  };
}
