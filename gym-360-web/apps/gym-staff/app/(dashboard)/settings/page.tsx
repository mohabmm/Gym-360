'use client';

import { useEffect, useState } from 'react';
import { PageHeader } from '@gym360/ui';
import { toast } from 'sonner';
import { useGym, useUpdateGym, useUpdateBranding, type GymProfile } from '@/lib/hooks/useGym';
import { useStaffFlags } from '@/lib/feature-flags';
import { FEATURE_FLAG_KEYS as K } from '@gym360/ui';
import { apiErrorMessage } from '@/lib/api-error';
import { BrandingSection } from '@/components/settings/BrandingSection';
import { EMPTY_PROFILE, GymProfileSection, type GymProfileForm } from '@/components/settings/GymProfileSection';
import { AmenitiesSection } from '@/components/settings/AmenitiesSection';
import { OperatingHoursSection } from '@/components/settings/OperatingHoursSection';

// Server fields of the profile form.
function profileFromGym(gym: GymProfile): GymProfileForm {
  return {
    name: gym.name ?? '',
    description: gym.description ?? '',
    phone: gym.phone ?? '',
    email: gym.email ?? '',
    website: gym.website ?? '',
    street: gym.street ?? '',
    city: gym.city ?? '',
    area: gym.area ?? '',
  };
}

const DEFAULT_COLORS = { primaryColor: '#C41E3A', accentColor: '#D4AF37' };

/** What is typed on the page, started from the saved gym. */
function useSettingsForm(gym: GymProfile | null | undefined) {
  const [profile, setProfile] = useState<GymProfileForm>(EMPTY_PROFILE);
  const [colors, setColors] = useState(DEFAULT_COLORS);
  // Only push branding when the user actually edits a color — branding is a
  // Pro-gated endpoint (400 otherwise), so an untouched save must not call it
  // and sink an otherwise-fine profile save.
  const [colorsTouched, setColorsTouched] = useState(false);

  // Once per gym: saving the amenities loads the gym again, and that must not undo what is typed here.
  const [filledFor, setFilledFor] = useState<string>();
  useEffect(() => {
    if (!gym || filledFor === gym.id) return;
    setFilledFor(gym.id);
    setProfile(profileFromGym(gym));
    setColors((current) => ({
      primaryColor: gym.primaryColor || current.primaryColor,
      accentColor: gym.secondaryColor || current.accentColor,
    }));
  }, [gym, filledFor]);

  return {
    profile,
    colors,
    colorsTouched,
    isFilled: !!gym && filledFor === gym.id,
    updateField: (field: keyof GymProfileForm, value: string) => setProfile((current) => ({ ...current, [field]: value })),
    changeColors: (changed: Partial<typeof DEFAULT_COLORS>) => {
      setColors((current) => ({ ...current, ...changed }));
      setColorsTouched(true);
    },
    colorsSaved: () => setColorsTouched(false),
  };
}

type SettingsForm = ReturnType<typeof useSettingsForm>;

/** Runs one part of the save; false when it was refused, which is told on the screen. */
async function saved(work: Promise<unknown>, refusedText: string) {
  try {
    await work;
    return true;
  } catch (err: unknown) {
    toast.error(apiErrorMessage(err, refusedText));
    return false;
  }
}

function useSaveSettings(gym: GymProfile | null | undefined, form: SettingsForm) {
  const updateGym = useUpdateGym();
  const updateBranding = useUpdateBranding();

  // Branding only when the user actually changed a color. Dedicated endpoint;
  // the BE replaces the whole Branding object, so pass through existing
  // logo/cover to avoid wiping them. Returns false when the save failed.
  const saveBrandingIfTouched = async () => {
    if (!form.colorsTouched) return true;
    const branding = {
      primaryColor: form.colors.primaryColor,
      secondaryColor: form.colors.accentColor,
      logoUrl: gym?.logoUrl,
      coverPhotoUrl: gym?.coverPhotoUrl,
    };
    const isSaved = await saved(updateBranding.mutateAsync(branding), 'Profile saved, but branding colors need a Pro plan.');
    if (isSaved) form.colorsSaved();
    return isSaved;
  };

  // Profile save first — independent of branding so a Pro-gated branding
  // failure can't mask a successful profile save.
  const save = async () => {
    if (!(await saved(updateGym.mutateAsync(form.profile), 'Failed to save settings.'))) return;
    if (await saveBrandingIfTouched()) toast.success('Settings saved successfully!');
  };

  return { save, saving: updateGym.isPending || updateBranding.isPending };
}

export default function SettingsPage() {
  const { data: gym } = useGym();
  const showBranding = useStaffFlags().isEnabled(K.GYM_BRANDING);
  const form = useSettingsForm(gym);
  const { save, saving } = useSaveSettings(gym, form);

  return (
    <div className="space-y-6">
      <PageHeader title="Settings" description="Manage your gym profile and preferences" />
      <GymProfileSection profile={form.profile} onChange={form.updateField} onSave={save} saveDisabled={!form.isFilled || saving} />
      <OperatingHoursSection />
      {showBranding && (
        <BrandingSection
          gymName={form.profile.name}
          {...form.colors}
          onPrimaryColorChange={(primaryColor) => form.changeColors({ primaryColor })}
          onAccentColorChange={(accentColor) => form.changeColors({ accentColor })}
        />
      )}
      <AmenitiesSection saved={gym?.amenities} />
    </div>
  );
}
