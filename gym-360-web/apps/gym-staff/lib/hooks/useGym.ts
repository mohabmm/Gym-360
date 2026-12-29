import { useQuery, useMutation, useQueryClient } from '@tanstack/react-query';
import { useSession } from 'next-auth/react';
import apiClient from '@/lib/api-client';

export interface GymProfile {
  id: string;
  name: string;
  /** The server's word: Active, Suspended, Terminated… */
  status: string;
  description?: string;
  phone?: string;
  email?: string;
  website?: string;
  street?: string;
  city?: string;
  area?: string;
  amenities: string[];
  // Branding — carried through so settings can hydrate the color pickers and
  // preserve logo/cover on a branding save (the BE replaces the whole object).
  logoUrl?: string;
  coverPhotoUrl?: string;
  primaryColor?: string;
  secondaryColor?: string;
}

/** A gym made for a new owner starts with a made-up phone and address: blanks to fill in, not details to show. */
const MADE_UP_PHONE = '+200000000000';
const MADE_UP_STREET = 'TBD';

/* eslint-disable @typescript-eslint/no-explicit-any */
// Contact fields may sit under `contact` or flat on the gym.
function normaliseContact(g: any) {
  return {
    phone: (g.contact?.phone ?? g.phone ?? '').replace(MADE_UP_PHONE, ''),
    email: g.contact?.email ?? g.email ?? '',
    website: g.contact?.website ?? g.website ?? '',
  };
}

function normaliseAddress(address: any = {}) {
  if (address.street === MADE_UP_STREET) return { street: '', city: '', area: '' };
  return {
    street: address.street ?? '',
    city: address.city ?? '',
    area: address.area ?? address.state ?? '',
  };
}

function normaliseBranding(branding: any = {}) {
  return {
    logoUrl: branding.logoUrl ?? undefined,
    coverPhotoUrl: branding.coverPhotoUrl ?? undefined,
    primaryColor: branding.primaryColor ?? undefined,
    secondaryColor: branding.secondaryColor ?? undefined,
  };
}

function normaliseGym(g: any): GymProfile {
  return {
    id: g.id ?? g.gymId ?? '',
    name: g.name ?? '',
    status: g.status ?? '',
    description: g.description ?? '',
    amenities: g.amenities ?? [],
    ...normaliseContact(g),
    ...normaliseAddress(g.address ?? undefined),
    ...normaliseBranding(g.branding ?? undefined),
  };
}
/* eslint-enable @typescript-eslint/no-explicit-any */

// BE AddressDto requires street/city/country (validator NotEmpty). The UI
// only collects street/city/area, so map area→state, default country to
// Egypt, and send zipCode. Without `country` the save 400s.
function hasAnyValue(...values: (string | undefined)[]) {
  return values.some(Boolean);
}

function toAddressDto(data: Partial<GymProfile>) {
  if (!hasAnyValue(data.street, data.city, data.area)) return undefined;
  return { street: data.street ?? '', city: data.city ?? '', state: data.area ?? '', country: 'Egypt', zipCode: '' };
}

function toContactDto(data: Partial<GymProfile>) {
  if (!hasAnyValue(data.phone, data.email, data.website)) return undefined;
  return { phone: data.phone, email: data.email, website: data.website };
}

export interface BrandingUpdate {
  primaryColor?: string;
  secondaryColor?: string;
  logoUrl?: string;
  coverPhotoUrl?: string;
}

export function useGym() {
  const { data: session } = useSession();
  const gymId = session?.user?.gymId;
  return useQuery<GymProfile | null>({
    queryKey: ['gym', gymId],
    enabled: !!gymId,
    queryFn: async () => {
      const res = await apiClient.get(`/gyms/${gymId}`);
      const g = res.data?.data;
      return g ? normaliseGym(g) : null;
    },
  });
}

export type GymStanding = 'running' | 'suspended' | 'closed';

const STANDINGS: Record<string, GymStanding> = { suspended: 'suspended', terminated: 'closed' };

/** Whether the gym may work now. Until the server says otherwise it may: a slow answer must not shut the desk out. */
export const standingOf = (gym: Pick<GymProfile, 'status'> | null | undefined): GymStanding => STANDINGS[gym?.status.toLowerCase() ?? ''] ?? 'running';

export const useGymStanding = () => standingOf(useGym().data);

export function useUpdateGym() {
  const { data: session } = useSession();
  const gymId = session?.user?.gymId;
  const qc = useQueryClient();
  return useMutation({
    mutationFn: async (data: Partial<GymProfile>) => {
      const res = await apiClient.put(`/gyms/${gymId}`, {
        name: data.name,
        description: data.description,
        address: toAddressDto(data),
        contact: toContactDto(data),
        amenities: data.amenities,
      });
      return res.data;
    },
    onSuccess: () => qc.invalidateQueries({ queryKey: ['gym', gymId] }),
  });
}

// Branding (colors/logo/cover) has its own endpoint — the general UpdateGym
// endpoint ignores branding fields. The BE replaces the whole Branding object,
// so callers must pass through existing logo/cover to avoid wiping them.
export function useUpdateBranding() {
  const { data: session } = useSession();
  const gymId = session?.user?.gymId;
  const qc = useQueryClient();
  return useMutation({
    mutationFn: async (data: BrandingUpdate) => {
      const res = await apiClient.put(`/gyms/${gymId}/branding`, {
        logoUrl: data.logoUrl ?? null,
        primaryColor: data.primaryColor ?? null,
        secondaryColor: data.secondaryColor ?? null,
        coverPhotoUrl: data.coverPhotoUrl ?? null,
      });
      return res.data;
    },
    onSuccess: () => qc.invalidateQueries({ queryKey: ['gym', gymId] }),
  });
}
