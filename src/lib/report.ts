import { apiGet } from './config';

export function downloadCsv(filename: string, rows: Array<Array<string | number>>) {
  const escape = (v: string | number) => `"${String(v).replace(/"/g, '""')}"`;
  const csv = rows.map((r) => r.map(escape).join(',')).join('\n');
  const blob = new Blob([csv], { type: 'text/csv;charset=utf-8;' });
  const url = URL.createObjectURL(blob);
  const a = document.createElement('a');
  a.href = url;
  a.download = filename;
  document.body.appendChild(a);
  a.click();
  a.remove();
  URL.revokeObjectURL(url);
}

export type Period = 'daily' | 'weekly' | 'monthly';

interface WorkerRow {
  worker_id: string;
  name: string;
  shift: string;
  assigned_zone: string;
  status: string;
}

interface StatusSummary {
  worker_id: string;
  name: string;
  shift: string;
  assigned_zone: string;
  health: { label: string; message: string };
  attendance_today: { status: string; entry_time: string | null };
  attendance_summary: { days_present: number; days_absent: number; cycle_name: string };
  ppe_compliance_record: { non_compliance_days: number; last_incident_reason: string; status: string };
}

const today = () => new Date().toISOString().slice(0, 10);

// Finds a worker by ID or (partial) name, downloads a one-worker CSV, and returns a short message for the UI.
export async function generateWorkerReport(query: string, period: Period, onlyWorkerId?: string): Promise<string> {
  const { workers } = await apiGet<{ workers: WorkerRow[] }>('/api/workers');
  const q = query.toLowerCase();
  const match = workers.find((w) => w.worker_id.toLowerCase() === q) || workers.find((w) => w.name.toLowerCase().includes(q));

  if (!match) return `No worker found for "${query}".`;
  if (onlyWorkerId && match.worker_id !== onlyWorkerId) return 'You can only generate your own report.';

  const s = await apiGet<StatusSummary>(`/api/worker/${encodeURIComponent(match.worker_id)}/status-summary`);
  downloadCsv(`MineOS_${s.worker_id}_${period}_${today()}.csv`, [
    ['Worker ID', s.worker_id],
    ['Name', s.name],
    ['Shift', s.shift],
    ['Zone', s.assigned_zone],
    ['Period', period],
    ['Days present', s.attendance_summary.days_present],
    ['Days absent', s.attendance_summary.days_absent],
    ['PPE non-compliance days', s.ppe_compliance_record.non_compliance_days],
    ['Last PPE incident', s.ppe_compliance_record.last_incident_reason],
    ['Today attendance', s.attendance_today.status],
    ['Health', s.health.label],
  ]);
  return `Report for ${s.name} (${s.worker_id}) downloaded.\nPresent ${s.attendance_summary.days_present} · Absent ${s.attendance_summary.days_absent} · Non-compliance ${s.ppe_compliance_record.non_compliance_days}`;
}

interface TeamSummary {
  generated_at: string;
  metrics: { total_registered_workers: number; ppe_compliance_rate: number; total_ppe_scans: number; compliant_scans: number; non_compliant_scans: number; critical_incidents_count: number };
  workers_audit: Array<{ worker_id: string; name: string; shift: string; assigned_zone: string; status: string; ppe_compliant: boolean; helmet_worn: boolean }>;
}

export async function downloadTeamReport(period: Period): Promise<void> {
  const r = await apiGet<TeamSummary>(`/api/reports/summary?period=${period}`);
  downloadCsv(`MineOS_team_${period}_${today()}.csv`, [
    ['Period', period],
    ['Generated', r.generated_at],
    ['Registered workers', r.metrics.total_registered_workers],
    ['PPE scans', r.metrics.total_ppe_scans],
    ['Compliant scans', r.metrics.compliant_scans],
    ['Non-compliant scans', r.metrics.non_compliant_scans],
    ['PPE compliance rate %', r.metrics.ppe_compliance_rate],
    ['Critical incidents', r.metrics.critical_incidents_count],
    [],
    ['Worker ID', 'Name', 'Shift', 'Zone', 'Status', 'PPE compliant', 'Helmet worn'],
    ...r.workers_audit.map((w) => [w.worker_id, w.name, w.shift, w.assigned_zone, w.status, w.ppe_compliant ? 'yes' : 'no', w.helmet_worn ? 'yes' : 'no']),
  ]);
}
