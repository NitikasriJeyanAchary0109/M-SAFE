import React, { useState } from 'react';
import { Navigate, useNavigate } from 'react-router-dom';
import { ROLE_META, useAuth } from '../context/AuthContext';
import { apiSend } from '../lib/config';
import { BrandHeader, DarkScreen, Field, GlassCard, ScreenFooter, YellowButton } from '../components/ui';

const SHIFTS = ['Shift A (06:00 - 14:00)', 'Shift B (14:00 - 22:00)', 'Shift C (22:00 - 06:00)'];
const ZONES = [
  { id: 'zone-a', label: 'Zone A' },
  { id: 'zone-b', label: 'Zone B' },
  { id: 'zone-c', label: 'Zone C' },
  { id: 'zone-d', label: 'Zone D' },
];

const SelectField: React.FC<{ label: string; value: string; onChange: (v: string) => void; options: Array<{ value: string; label: string }> }> = ({
  label,
  value,
  onChange,
  options,
}) => (
  <label className="block">
    <span className="mb-1 block text-[16px] text-white">{label}</span>
    <select
      className="h-[46px] w-full rounded-[15px] bg-[#fafafa] px-3 text-[15px] text-[#1a2a30] outline-none focus:ring-2 focus:ring-[#f7c863]"
      value={value}
      onChange={(e) => onChange(e.target.value)}
    >
      {options.map((o) => (
        <option key={o.value} value={o.value}>
          {o.label}
        </option>
      ))}
    </select>
  </label>
);

const PhotoSlot: React.FC = () => (
  <div className="flex h-[117px] w-[117px] shrink-0 items-center justify-center rounded-[28px] bg-[#f7c863] text-[13px] text-black/50">Photo</div>
);

interface FormState {
  id: string;
  name: string;
  designation: string;
  phone: string;
  dob: string;
  shift: string;
  blood_group: string;
  address: string;
  working_area: string;
  password: string;
  confirm: string;
}

const EMPTY: FormState = {
  id: '',
  name: '',
  designation: '',
  phone: '',
  dob: '',
  shift: SHIFTS[0],
  blood_group: '',
  address: '',
  working_area: 'zone-c',
  password: '',
  confirm: '',
};

type Kind = 'worker' | 'shift_incharge' | 'safety_officer';

const CONFIG: Record<Kind, { title: string; idLabel: string; allowed: string[]; submit: string }> = {
  worker: { title: 'Create Workers', idLabel: 'Worker ID', allowed: ['safety_officer', 'mine_manager'], submit: 'Create Account' },
  shift_incharge: { title: 'Create Shift In Charge', idLabel: 'Shift In Charge ID', allowed: ['safety_officer', 'mine_manager'], submit: 'Continue' },
  safety_officer: { title: 'Create Safety Officer', idLabel: 'Safety Officer ID', allowed: ['mine_manager'], submit: 'Continue' },
};

export const CreatePage: React.FC<{ kind: Kind }> = ({ kind }) => {
  const { user } = useAuth();
  const navigate = useNavigate();
  const [f, setF] = useState<FormState>(EMPTY);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState('');
  const [done, setDone] = useState('');

  const cfg = CONFIG[kind];
  const me = user!;
  if (!cfg.allowed.includes(me.role)) return <Navigate to={ROLE_META[me.role].home} replace />;

  const set = (key: keyof FormState) => (v: string) => setF((prev) => ({ ...prev, [key]: v }));
  const needsPassword = kind !== 'worker';

  const submit = async (e: React.FormEvent) => {
    e.preventDefault();
    setError('');
    if (needsPassword && f.password !== f.confirm) {
      setError('Password and Confirm Password do not match.');
      return;
    }

    setBusy(true);
    try {
      if (kind === 'worker') {
        await apiSend('/api/workers', 'POST', {
          worker_id: f.id.trim() || undefined,
          name: f.name.trim(),
          shift: f.shift,
          assigned_zone: f.working_area,
          contact_number: f.phone,
          dob: f.dob,
          blood_group: f.blood_group,
          address: f.address,
          working_area: ZONES.find((z) => z.id === f.working_area)?.label,
          designation: f.designation,
        });
      } else {
        await apiSend('/api/staff', 'POST', {
          role: kind,
          staff_id: f.id.trim(),
          name: f.name.trim(),
          designation: f.designation,
          phone: f.phone,
          dob: f.dob,
          shift: f.shift,
          blood_group: f.blood_group,
          address: f.address,
        });
      }
      setDone(`${f.name.trim()} was created.`);
      setF(EMPTY);
    } catch (err: any) {
      setError(err.message || 'Could not create the account.');
    } finally {
      setBusy(false);
    }
  };

  return (
    <DarkScreen>
      <BrandHeader title={cfg.title} onBack={() => navigate(ROLE_META[me.role].home)} />

      <form onSubmit={submit} className="mt-3">
        <GlassCard radius={40} className="!p-4">
          <div className="flex gap-3">
            <PhotoSlot />
            <div className="flex-1 space-y-2">
              <Field label={cfg.idLabel} value={f.id} onChange={set('id')} required={kind !== 'worker'} placeholder={kind === 'worker' ? 'auto if empty' : ''} />
              <Field label="Name" value={f.name} onChange={set('name')} required />
            </div>
          </div>

          <div className="mt-3 grid grid-cols-2 gap-x-3 gap-y-3">
            <Field label="Role" value={f.designation} onChange={set('designation')} />
            <Field label="Phone Number" value={f.phone} onChange={set('phone')} type="tel" />
            <Field label="DOB" value={f.dob} onChange={set('dob')} type="date" />
            <SelectField label="Shift" value={f.shift} onChange={set('shift')} options={SHIFTS.map((s) => ({ value: s, label: s.split(' (')[0] }))} />
            <Field label="Blood Group" value={f.blood_group} onChange={set('blood_group')} />
            {kind === 'worker' ? (
              <SelectField label="Working Area" value={f.working_area} onChange={set('working_area')} options={ZONES.map((z) => ({ value: z.id, label: z.label }))} />
            ) : (
              <div />
            )}
            <div className="col-span-2">
              <Field label="Address" value={f.address} onChange={set('address')} />
            </div>
            {needsPassword && (
              <>
                <Field label="Password" value={f.password} onChange={set('password')} type="password" />
                <Field label="Confirm Password" value={f.confirm} onChange={set('confirm')} type="password" />
              </>
            )}
          </div>

          {needsPassword && (
            <p className="mt-2 text-[12px] text-white/80">Sign-in uses the ID only; this password is not stored.</p>
          )}

          <YellowButton type="submit" disabled={busy} className="mt-4 !text-[20px]">
            {busy ? 'Saving…' : cfg.submit}
          </YellowButton>
          {error && <p className="mt-3 text-center text-[14px] text-[#ffd9d9]">{error}</p>}
          {done && <p className="mt-3 text-center text-[14px] text-[#d6ffd6]">{done}</p>}
        </GlassCard>
      </form>

      <ScreenFooter onDark links={[{ label: 'Back', to: ROLE_META[me.role].home }]} />
    </DarkScreen>
  );
};
