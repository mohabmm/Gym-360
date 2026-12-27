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

export default function SettingsPage() {
  const { data: gym } = useGym();
  const updateGym = useUpdateGym();
  const updateBranding = useUpdateBranding();
  const showBranding = useStaffFlags().isEnabled(K.GYM_BRANDING);
  const [profile, setProfile] = useState<GymProfileForm>(EMPTY_PROFILE);
  const [primaryColor, setPrimaryColor] = useState('#C41E3A');
  const [accentColor, setAccentColor] = useState('#D4AF37');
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
    if (gym.primaryColor) setPrimaryColor(gym.primaryColor);
    if (gym.secondaryColor) setAccentColor(gym.secondaryColor);
  }, [gym, filledFor]);

  const updateField = (field: keyof GymProfileForm, value: string) =>
    setProfile((current) => ({ ...current, [field]: value }));

  // Branding only when the user actually changed a color. Dedicated endpoint;
  // the BE replaces the whole Branding object, so pass through existing
  // logo/cover to avoid wiping them. Returns false when the save failed.
  const saveBrandingIfTouched = async () => {
    if (!colorsTouched) return true;
    try {
      await updateBranding.mutateAsync({
        primaryColor,
        secondaryColor: accentColor,
        logoUrl: gym?.logoUrl,
        coverPhotoUrl: gym?.coverPhotoUrl,
      });
      setColorsTouched(false);
      return true;
    } catch (err: unknown) {
      toast.error(apiErrorMessage(err, 'Profile saved, but branding colors need a Pro plan.'));
      return false;
    }
  };

  const handleSave = async () => {
    // Profile save first — independent of branding so a Pro-gated branding
    // failure can't mask a successful profile save.
    try {
      await updateGym.mutateAsync(profile);
    } catch (err: unknown) {
      toast.error(apiErrorMessage(err, 'Failed to save settings.'));
      return;
    }

    if (await saveBrandingIfTouched()) {
      toast.success('Settings saved successfully!');
    }
  };

  const onColorChange = (setColor: (color: string) => void) => (color: string) => {
    setColor(color);
    setColorsTouched(true);
  };

  return (
    <div className="space-y-6">
      <PageHeader title="Settings" description="Manage your gym profile and preferences" />
      <GymProfileSection profile={profile} onChange={updateField} onSave={handleSave}
        saveDisabled={!gym || filledFor !== gym.id || updateGym.isPending || updateBranding.isPending} />
      <OperatingHoursSection />
      {showBranding && (
      <BrandingSection
        gymName={profile.name}
        primaryColor={primaryColor}
        accentColor={accentColor}
        onPrimaryColorChange={onColorChange(setPrimaryColor)}
        onAccentColorChange={onColorChange(setAccentColor)}
      />
      )}
      <AmenitiesSection saved={gym?.amenities} />
    </div>
  );
}
