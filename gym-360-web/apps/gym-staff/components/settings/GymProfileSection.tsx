import { Field, INPUT_CLASS, SaveButton, SettingsCard } from './SettingsCard';

export interface GymProfileForm {
  name: string;
  description: string;
  phone: string;
  email: string;
  website: string;
  street: string;
  city: string;
  area: string;
}

export const EMPTY_PROFILE: GymProfileForm = {
  name: '',
  description: '',
  phone: '',
  email: '',
  website: '',
  street: '',
  city: '',
  area: '',
};

const HALF_INPUT_CLASS = INPUT_CLASS.replace('w-full', 'flex-1');

interface Props {
  profile: GymProfileForm;
  onChange: (field: keyof GymProfileForm, value: string) => void;
  onSave: () => void;
  /** Until the saved details are in the boxes, and while they are being saved. */
  saveDisabled: boolean;
}

export function GymProfileSection({ profile, onChange, onSave, saveDisabled }: Props) {
  const input = (field: keyof GymProfileForm, extra: { placeholder?: string; className?: string } = {}) => (
    <input
      value={profile[field]}
      onChange={(e) => onChange(field, e.target.value)}
      placeholder={extra.placeholder}
      className={extra.className ?? INPUT_CLASS}
    />
  );

  return (
    <SettingsCard title="Gym Profile">
      <div className="grid grid-cols-1 md:grid-cols-2 gap-4">
        <Field label="Gym Name">{input('name')}</Field>
        <Field label="Phone">{input('phone')}</Field>
        <Field label="Email">{input('email')}</Field>
        <Field label="Website">{input('website', { placeholder: 'https://firstgym.eg' })}</Field>
        <Field label="Address">{input('street')}</Field>
        <Field label="City / Area">
          <div className="flex gap-2">
            {input('city', { className: HALF_INPUT_CLASS })}
            {input('area', { className: HALF_INPUT_CLASS })}
          </div>
        </Field>
        <Field label="Description" className="md:col-span-2">
          <textarea
            value={profile.description}
            onChange={(e) => onChange('description', e.target.value)}
            rows={3}
            className="w-full px-3 py-2 rounded-xl border border-border bg-background text-sm focus:outline-none focus:ring-2 focus:ring-primary/30 resize-none"
          />
        </Field>
      </div>

      <SaveButton onClick={onSave} disabled={saveDisabled}>Save Changes</SaveButton>
    </SettingsCard>
  );
}
