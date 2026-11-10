import React, { useState } from 'react';
import { useNavigate } from 'react-router-dom';
import { ROLE_META, useAuth } from '../context/AuthContext';
import { usePoll } from '../hooks/usePoll';
import { useTeamSummary } from '../hooks/useTeamSummary';
import { downloadTeamReport, generateWorkerReport, Period } from '../lib/report';
import { Field, LightScreen, Pill, ReportSearch, ScreenFooter, SummaryPanel, ValueBox } from '../components/ui';

const initials = (name: string) =>
  name
    .split(/\s+/)
    .filter(Boolean)
    .slice(0, 2)
    .map((p) => p[0]?.toUpperCase())
    .join('');

const StaffHeader: React.FC<{ name: string }> = ({ name }) => (
  <div className="flex items-start justify-between px-2">
    <h1 className={`max-w-[230px] font-extrabold leading-[1.05] tracking-tight ${name.length > 14 ? 'text-[28px]' : 'text-[40px]'}`}>{name.toUpperCase()}</h1>
    <div className="flex h-[117px] w-[117px] items-center justify-center rounded-[28px] bg-[#f7c863] text-[34px] font-bold text-black/70">
      {initials(name)}
    </div>
  </div>
);

const TealCard: React.FC<{ children: React.ReactNode; className?: string }> = ({ children, className = '' }) => (
  <div className={`rounded-[32px] bg-[#7a9ba0] p-4 ${className}`}>{children}</div>
);

const TeamSummary: React.FC = () => {
  const [period, setPeriod] = useState<Period>('weekly');
  const t = useTeamSummary(period);
  return (
    <SummaryPanel
      light
      present={t.present}
      absent={t.absent}
      nonCompliance={t.nonCompliance}
      loading={!t.loaded}
      period={period}
      onPeriod={setPeriod}
      onGenerate={() => downloadTeamReport(period).catch(() => alert('Could not reach the server to build the report.'))}
    />
  );
};

/* Home for Shift In Charge (Figma "iPhone 16 - 24") and Safety Officer (Figma "iPhone 16 - 15" lower variant) */
export const StaffHomePage: React.FC = () => {
  const { user } = useAuth();
  const navigate = useNavigate();
  const me = user!;
  const isSafety = me.role === 'safety_officer';
  const meta = ROLE_META[me.role];
  const [period] = useState<Period>('weekly');
  const [onDuty, setOnDuty] = useState(true);

  return (
    <LightScreen>
      <StaffHeader name={me.name} />

      <TealCard className="mt-5">
        <div className="flex items-end gap-3">
          <div className="flex-1">
            <ValueBox label={meta.idLabel} value={me.id} />
          </div>
          <div className="flex-1">
            <ValueBox label="Role" value={me.designation || meta.label} />
          </div>
          <button
            role="switch"
            aria-checked={onDuty}
            aria-label="On duty"
            onClick={() => setOnDuty((v) => !v)}
            className={`mb-2 h-[26px] w-[46px] rounded-full p-[3px] transition ${onDuty ? 'bg-[#7be07b]' : 'bg-white'}`}
          >
            <span className={`block h-5 w-5 rounded-full bg-[#4f7c82] transition ${onDuty ? 'translate-x-5' : ''}`} />
          </button>
        </div>
        {isSafety && (
          <div className="mt-4 flex gap-3">
            <Pill active className="flex-1 !py-2" onClick={() => navigate('/create/worker')}>
              Create Workers
            </Pill>
            <Pill active className="flex-1 !py-2" onClick={() => navigate('/create/shift-in-charge')}>
              Create Shift In Charge
            </Pill>
          </div>
        )}
      </TealCard>

      <div className="mt-5">
        <ReportSearch
          light
          placeholder={isSafety ? 'search by id or name or shift' : 'search by id or name'}
          onGenerate={(q) => generateWorkerReport(q, period)}
        />
      </div>

      <div className="mt-5">
        <TeamSummary />
      </div>

      <ScreenFooter links={[{ label: 'Profile', to: `${meta.home}/profile` }]} />
    </LightScreen>
  );
};

/* Details view (Figma "iPhone 16 - 25" for Shift In Charge, "iPhone 16 - 10" for Safety Officer) */
export const StaffProfilePage: React.FC = () => {
  const { user } = useAuth();
  const navigate = useNavigate();
  const me = user!;
  const meta = ROLE_META[me.role];

  return (
    <LightScreen>
      <StaffHeader name={me.name} />

      <TealCard className="mt-5">
        <div className="grid grid-cols-2 gap-x-4 gap-y-3">
          <Field label={meta.idLabel} value={me.id} readOnly />
          <Field label="Shift" value={me.shift} readOnly />
          <Field label="DOB" value={me.dob} readOnly />
          <Field label="Phone Number" value={me.phone} readOnly />
          <Field label="Blood Group" value={me.blood_group} readOnly />
          <Field label="Working Area" value={me.working_area} readOnly />
          <div className="col-span-2">
            <Field label="Address" value={me.address} readOnly multiline />
          </div>
        </div>
        {me.role === 'safety_officer' && (
          <Pill active className="mt-4 w-full !py-2" onClick={() => navigate('/create/worker')}>
            Create Workers
          </Pill>
        )}
      </TealCard>

      <div className="mt-5">
        <TeamSummary />
      </div>

      <ScreenFooter links={[{ label: 'Home', to: meta.home }]} />
    </LightScreen>
  );
};

/* Mine manager (Figma "iPhone 16 - 12") */
interface StaffRow {
  id: string;
  name: string;
  role: string;
  designation?: string;
  shift: string;
}

export const ManagerPage: React.FC = () => {
  const { user } = useAuth();
  const navigate = useNavigate();
  const me = user!;
  const staff = usePoll<{ staff: StaffRow[] }>('/api/staff', 6000);
  const roleLabel = (r: string) => (r === 'safety_officer' ? 'Safety Officer' : r === 'shift_incharge' ? 'Shift In Charge' : 'Mine Manager');

  return (
    <LightScreen>
      <StaffHeader name={me.name} />

      <TealCard className="mt-5">
        <div className="grid grid-cols-2 gap-x-4 gap-y-3">
          <Field label="Mine Manager ID" value={me.id} readOnly />
          <Field label="Name" value={me.name} readOnly />
          <Field label="Role" value={me.designation || 'Mine Manager'} readOnly />
          <Field label="Phone Number" value={me.phone} readOnly />
          <Field label="DOB" value={me.dob} readOnly />
          <Field label="Shift" value={me.shift} readOnly />
          <Field label="Blood Group" value={me.blood_group} readOnly />
          <div />
          <div className="col-span-2">
            <Field label="Address" value={me.address} readOnly />
          </div>
        </div>
        <div className="mt-4 flex gap-3">
          <Pill active className="flex-1 !py-2" onClick={() => navigate('/create/safety-officer')}>
            Create Safety Officer
          </Pill>
          <Pill active className="flex-1 !py-2" onClick={() => navigate('/create/shift-in-charge')}>
            Shift In Charge
          </Pill>
        </div>
      </TealCard>

      <TealCard className="mt-5 min-h-[160px] text-white">
        <h2 className="mb-2 text-[15px] font-bold">Officers &amp; Shift In Charge</h2>
        {staff.data ? (
          <ul className="divide-y divide-white/20 text-[14px]">
            {staff.data.staff
              .filter((s) => s.role !== 'mine_manager')
              .map((s) => (
                <li key={s.id} className="flex items-center justify-between py-2">
                  <span>
                    <span className="font-bold">{s.name}</span>
                    <span className="block text-[12px] text-white/80">{s.shift || '—'}</span>
                  </span>
                  <span className="text-right text-[12px]">
                    {s.designation || roleLabel(s.role)}
                    <span className="block font-mono">{s.id}</span>
                  </span>
                </li>
              ))}
          </ul>
        ) : (
          <p className="text-[13px] text-white/80">{staff.error ? `Could not load staff: ${staff.error}` : 'Loading…'}</p>
        )}
      </TealCard>

      <ScreenFooter />
    </LightScreen>
  );
};
