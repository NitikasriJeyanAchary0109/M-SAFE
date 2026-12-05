import React, { useState } from 'react';
import { useNavigate } from 'react-router-dom';
import { useAuth } from '../context/AuthContext';
import { usePoll } from '../hooks/usePoll';
import { generateWorkerReport, Period, downloadCsv } from '../lib/report';
import { Badge, ACHIEVEMENTS } from '../components/Badges';
import { BrandHeader, DarkScreen, Field, GlassCard, LightScreen, Pill, ReportSearch, ScreenFooter, SummaryPanel, ValueBox } from '../components/ui';

interface LatestReadings {
  wearables?: Record<string, { heart_rate: number; spo2: number; sos_triggered: boolean; mpu6050?: { fall_detected: boolean } }>;
  helmets?: Record<string, { helmet_worn: boolean }>;
}

interface StatusSummary {
  attendance_summary: { days_present: number; days_absent: number };
  ppe_compliance_record: { non_compliance_days: number };
}

const initials = (name: string) =>
  name
    .split(/\s+/)
    .filter(Boolean)
    .slice(0, 2)
    .map((p) => p[0]?.toUpperCase())
    .join('');

const Achievements: React.FC = () => (
  <GlassCard radius={32} className="!p-4">
    <div className="flex justify-center">
      <span className="rounded-full bg-[#f7c863] px-6 py-1 text-[16px] font-bold text-black">Achievements</span>
    </div>
    <div className="mt-4 grid grid-cols-3 place-items-center gap-y-4">
      {ACHIEVEMENTS.map((a) => (
        <Badge key={a.kind} kind={a.kind} label={a.label} size={78} />
      ))}
    </div>
  </GlassCard>
);

function useWorkerSummary(workerId: string) {
  const { data } = usePoll<StatusSummary>(`/api/worker/${encodeURIComponent(workerId)}/status-summary`, 5000);
  return {
    present: data ? data.attendance_summary.days_present : '–',
    absent: data ? data.attendance_summary.days_absent : '–',
    nonCompliance: data ? data.ppe_compliance_record.non_compliance_days : '–',
  };
}

/* ---------------- dark dashboard (Figma "iPhone 16 - 28") ---------------- */

export const WorkerDashboardPage: React.FC = () => {
  const { user } = useAuth();
  const navigate = useNavigate();
  const [period, setPeriod] = useState<Period>('weekly');
  const me = user!;

  const live = usePoll<LatestReadings>('/api/readings/latest', 2500);
  const summary = useWorkerSummary(me.id);

  const w = live.data?.wearables?.[me.id];
  const helmet = live.data?.helmets?.[me.id];
  const fall = Boolean(w?.mpu6050?.fall_detected);
  const sos = Boolean(w?.sos_triggered);

  const status = (alert: boolean, hasData: boolean) => (
    <div className={`text-[16px] font-bold ${alert ? 'text-[#ff8a8a]' : 'text-white'}`}>{!hasData ? '–' : alert ? 'ALERT' : 'normal'}</div>
  );

  return (
    <DarkScreen>
      <button className="block w-full text-left" onClick={() => navigate('/worker/profile')}>
        <BrandHeader title={me.name.toUpperCase()} />
      </button>

      <div className="mt-3 space-y-4">
        <GlassCard radius={40} className="!p-4">
          <div className="flex gap-4">
            <button
              onClick={() => navigate('/worker/profile')}
              className="flex h-[150px] w-[140px] shrink-0 items-center justify-center rounded-[40px] bg-white text-[36px] font-bold text-[#4f7c82]"
              aria-label="Open profile"
            >
              {initials(me.name)}
            </button>
            <div className="flex-1 space-y-3">
              <ValueBox label="Worker ID" value={me.id} />
              <ValueBox label="Shift" value={me.shift} />
            </div>
          </div>
        </GlassCard>

        <GlassCard radius={40} className="!p-5">
          <div className="grid grid-cols-2 gap-y-5 text-center">
            <div>
              <div className="text-[16px]">Heart Rate</div>
              <div className="text-[20px]">{w ? `${w.heart_rate} bpm` : '–'}</div>
            </div>
            <div>
              <div className="text-[16px]">SPO2</div>
              <div className="text-[20px]">{w ? `${w.spo2}%` : '–'}</div>
            </div>
            <div>
              <div className="text-[16px] font-bold">FALL DETECTION</div>
              {status(fall, Boolean(w))}
            </div>
            <div>
              <div className="text-[16px] font-bold">SOS ALERT</div>
              {status(sos, Boolean(w))}
            </div>
            <div className="col-span-2">
              <div className="text-[16px] font-bold">Helmet Status</div>
              <div className={`text-[16px] font-bold ${helmet && !helmet.helmet_worn ? 'text-[#ff8a8a]' : 'text-white'}`}>
                {!helmet ? '–' : helmet.helmet_worn ? 'Worn' : 'Removed'}
              </div>
            </div>
          </div>
          {live.error && !w && <p className="mt-3 text-center text-[13px] text-[#ffd9d9]">Live data unavailable: {live.error}</p>}
        </GlassCard>

        <ReportSearch onGenerate={(q) => generateWorkerReport(q, period, me.id)} />

        <SummaryPanel
          {...summary}
          period={period}
          onPeriod={setPeriod}
          onGenerate={() =>
            downloadCsv(`MineOS_${me.id}_${period}.csv`, [
              ['Worker ID', me.id],
              ['Name', me.name],
              ['Period', period],
              ['Present', summary.present],
              ['Absent', summary.absent],
              ['Non-compliance', summary.nonCompliance],
            ])
          }
        />

        <Achievements />
      </div>

      <ScreenFooter onDark links={[{ label: 'Profile', to: '/worker/profile' }]} />
    </DarkScreen>
  );
};

/* ---------------- light profile (Figma "iPhone 16 - 11") ---------------- */

const Donut: React.FC<{ present: number; absent: number; nonCompliance: number }> = ({ present, absent, nonCompliance }) => {
  const total = Math.max(1, present + absent + nonCompliance);
  const r = 40;
  const c = 2 * Math.PI * r;
  const parts = [
    { v: present, color: '#7be07b' },
    { v: absent, color: '#d97a7a' },
    { v: nonCompliance, color: '#f0a53a' },
  ];
  let offset = 0;
  return (
    <svg width="130" height="130" viewBox="0 0 100 100" role="img" aria-label="Performance analytics">
      <circle cx="50" cy="50" r={r} fill="none" stroke="#d3d5d6" strokeWidth="16" />
      {parts.map((p, i) => {
        const len = (p.v / total) * c;
        const el = (
          <circle
            key={i}
            cx="50"
            cy="50"
            r={r}
            fill="none"
            stroke={p.color}
            strokeWidth="16"
            strokeDasharray={`${len} ${c - len}`}
            strokeDashoffset={-offset}
            transform="rotate(-90 50 50)"
          />
        );
        offset += len;
        return el;
      })}
    </svg>
  );
};

export const WorkerProfilePage: React.FC = () => {
  const { user } = useAuth();
  const me = user!;
  const s = useWorkerSummary(me.id);
  const num = (v: number | string) => (typeof v === 'number' ? v : 0);

  return (
    <LightScreen>
      <div className="flex items-start justify-between px-2">
        <h1 className={`max-w-[230px] font-extrabold leading-[1.05] tracking-tight ${me.name.length > 14 ? 'text-[28px]' : 'text-[40px]'}`}>{me.name.toUpperCase()}</h1>
        <div className="flex h-[117px] w-[117px] items-center justify-center rounded-[28px] bg-[#f7c863] text-[34px] font-bold text-black/70">
          {initials(me.name)}
        </div>
      </div>

      <div className="mt-5 rounded-[32px] bg-[#7a9ba0] p-4">
        <div className="grid grid-cols-2 gap-x-4 gap-y-3">
          <Field label="Worker ID" value={me.id} readOnly />
          <Field label="Shift" value={me.shift} readOnly />
          <Field label="DOB" value={me.dob} readOnly />
          <Field label="Phone Number" value={me.phone} readOnly />
          <Field label="Blood Group" value={me.blood_group} readOnly />
          <Field label="Working Area" value={me.working_area} readOnly />
          <div className="col-span-2">
            <Field label="Address" value={me.address} readOnly multiline />
          </div>
        </div>
      </div>

      <div className="mt-5 rounded-[32px] bg-[#7a9ba0] p-4">
        <div className="flex items-center gap-4">
          <Donut present={num(s.present)} absent={num(s.absent)} nonCompliance={num(s.nonCompliance)} />
          <div className="flex-1 text-white">
            <div className="text-[14px]">Performance Analytics</div>
            <div className="mt-1 grid grid-cols-3 gap-1 text-center text-[11px] font-bold">
              <div>
                Present<div className="text-[22px] text-[#7be07b]">{s.present}</div>
              </div>
              <div>
                Absent<div className="text-[22px] text-[#ffb0b0]">{s.absent}</div>
              </div>
              <div>
                Non-Compl.<div className="text-[22px] text-[#f7c863]">{s.nonCompliance}</div>
              </div>
            </div>
          </div>
        </div>
        <div className="mt-4 flex justify-center">
          <Pill active>Achievements</Pill>
        </div>
        <div className="mt-3 grid grid-cols-3 place-items-center gap-y-3">
          {ACHIEVEMENTS.map((a) => (
            <Badge key={a.kind} kind={a.kind} label={a.label} size={72} />
          ))}
        </div>
      </div>

      <ScreenFooter links={[{ label: 'Dashboard', to: '/worker' }]} />
    </LightScreen>
  );
};
