import crypto from 'crypto';
import { db } from '../routes/ingestion';
import {
  canSeeWorker,
  fmtTime,
  latestZoneReadings,
  missingItems,
  Period,
  periodLabel,
  periodStart,
  stripEmoji,
  Viewer,
  workerStats,
  workersVisibleTo,
} from './records';

export type ReportType = 'individual_compliance' | 'shift_safety_report' | 'ppe_compliance_statutory' | 'mine_operations_summary';

export const REPORT_TYPES: ReportType[] = ['individual_compliance', 'shift_safety_report', 'ppe_compliance_statutory', 'mine_operations_summary'];

export const REPORT_TITLES: Record<ReportType, string> = {
  individual_compliance: 'Individual Attendance and PPE Compliance Report',
  shift_safety_report: 'Shift Safety Report',
  ppe_compliance_statutory: 'PPE Compliance Statutory Register',
  mine_operations_summary: 'Mine Operations Summary',
};

const ALLOWED: Record<string, ReportType[]> = {
  mine_worker: ['individual_compliance'],
  shift_incharge: ['individual_compliance', 'shift_safety_report'],
  safety_officer: REPORT_TYPES,
  mine_manager: REPORT_TYPES,
};

export const DEFAULT_REPORT: Record<string, ReportType> = {
  mine_worker: 'individual_compliance',
  shift_incharge: 'shift_safety_report',
  safety_officer: 'ppe_compliance_statutory',
  mine_manager: 'mine_operations_summary',
};

export const allowedReportTypes = (role: string): ReportType[] => ALLOWED[role] || [];

export interface ReportSection {
  heading: string;
  text?: string;
  table?: { columns: string[]; rows: Array<Array<string | number>> };
}

export interface Report {
  id: string;
  type: ReportType;
  title: string;
  period: Period;
  period_label: string;
  generated_at: string;
  prepared_by: { id: string; name: string; role: string };
  scope: string;
  sections: ReportSection[];
}

export class ReportError extends Error {}

const ROLE_LABEL: Record<string, string> = {
  mine_worker: 'Mine Worker',
  shift_incharge: 'Shift In Charge',
  safety_officer: 'Safety Officer',
  mine_manager: 'Mine Manager',
};

const ZONES = ['zone-a', 'zone-b', 'zone-c', 'zone-d'];
const inWindow = (iso: string, since: number) => new Date(iso).getTime() >= since;

function alertRows(alerts: any[]) {
  return alerts.slice(0, 25).map((a) => [fmtTime(a.timestamp), a.severity, a.type, a.worker_id || '-', a.zone_id || '-', stripEmoji(a.message).slice(0, 90)]);
}
const ALERT_COLS = ['Time', 'Severity', 'Type', 'Worker', 'Zone', 'Message'];

function individual(viewer: Viewer, since: number, workerId?: string): { sections: ReportSection[]; scope: string } {
  const id = workerId || (viewer.role === 'mine_worker' ? viewer.id : '');
  if (!id) throw new ReportError('A worker ID is required for an individual report.');
  const w = db.workers.find((x) => x.worker_id.toLowerCase() === id.toLowerCase());
  if (!w) throw new ReportError(`Worker ${id} was not found.`);
  if (!canSeeWorker(viewer, w.worker_id)) throw new ReportError(`You are not permitted to report on worker ${w.worker_id}.`);

  const s = workerStats(w, since);
  const v = s.wearable;
  return {
    scope: `Worker ${w.worker_id} (${w.name})`,
    sections: [
      {
        heading: 'Worker details',
        table: {
          columns: ['Field', 'Value'],
          rows: [
            ['Worker ID', w.worker_id],
            ['Name', w.name],
            ['Shift', w.shift],
            ['Assigned zone', w.assigned_zone],
            ['Status', w.status || 'active'],
            ['RFID tag', w.rfid_tag],
          ],
        },
      },
      {
        heading: 'Entry and compliance summary',
        table: {
          columns: ['Measure', 'Value'],
          rows: [
            ['PPE entry scans', s.scans.length],
            ['Compliant scans', s.compliantScans],
            ['Non-compliant scans', s.nonCompliantScans.length],
            ['Days with a compliant entry scan', s.daysWithCompliantScan],
            ['Non-compliance days', s.nonComplianceDays],
            [
              'Last non-compliance',
              s.lastNonCompliance ? `${fmtTime(s.lastNonCompliance.timestamp)} - missing ${missingItems(s.lastNonCompliance).join(', ') || 'gear'}` : 'None on record',
            ],
          ],
        },
      },
      {
        heading: 'PPE scan log',
        table: {
          columns: ['Time', 'Gate', 'Helmet', 'Vest', 'Gloves', 'Boots', 'Result'],
          rows: [...s.scans]
            .sort((a, b) => +new Date(b.timestamp) - +new Date(a.timestamp))
            .slice(0, 15)
            .map((l) => [fmtTime(l.timestamp), l.gate_id || '-', l.helmet ? 'yes' : 'NO', l.vest ? 'yes' : 'NO', l.gloves ? 'yes' : 'NO', l.boots ? 'yes' : 'NO', l.compliant ? 'Compliant' : 'Non-compliant']),
        },
      },
      s.alerts.length
        ? { heading: 'Alerts involving this worker', table: { columns: ALERT_COLS, rows: alertRows(s.alerts) } }
        : { heading: 'Alerts involving this worker', text: 'No alerts on record for this worker in the selected period.' },
      {
        heading: 'Current status',
        text: v
          ? `Latest wearable reading (${fmtTime(v.timestamp)}): heart rate ${v.heart_rate} bpm, SpO2 ${v.spo2} percent, fall ${v.mpu6050?.fall_detected ? 'detected' : 'not detected'}, SOS ${v.sos_triggered ? 'ACTIVE' : 'not active'}. Helmet worn: ${s.helmetWorn === null ? 'unknown' : s.helmetWorn ? 'yes' : 'no'}.`
          : 'No wearable reading is on record for this worker.',
      },
    ],
  };
}

function shiftReport(viewer: Viewer, since: number, shift?: string): { sections: ReportSection[]; scope: string } {
  const label = (shift || viewer.shift || '').match(/shift\s+[abc]/i)?.[0];
  let workers = workersVisibleTo(viewer);
  if (viewer.role !== 'shift_incharge' && label) workers = workers.filter((w) => (w.shift || '').toLowerCase().includes(label.toLowerCase()));
  const scopeText = label ? label.replace(/\b\w/g, (c) => c.toUpperCase()) : 'All shifts';
  const stats = workers.map((w) => workerStats(w, since));
  const ids = new Set(workers.map((w) => w.worker_id));
  const alerts = db.alerts.filter((a) => inWindow(a.timestamp, since) && (!a.worker_id || ids.has(a.worker_id)));
  const zonesInUse = new Set(workers.map((w) => w.assigned_zone));
  const scans = stats.reduce((n, s) => n + s.scans.length, 0);
  const bad = stats.reduce((n, s) => n + s.nonCompliantScans.length, 0);

  return {
    scope: scopeText,
    sections: [
      {
        heading: 'Shift overview',
        table: {
          columns: ['Measure', 'Value'],
          rows: [
            ['Shift', scopeText],
            ['Workers on this shift', workers.length],
            ['PPE entry scans', scans],
            ['Non-compliant scans', bad],
            ['Compliance rate', `${scans ? Math.round(((scans - bad) / scans) * 100) : 100}%`],
            ['Alerts in period', alerts.length],
            ['Critical alerts in period', alerts.filter((a) => a.severity === 'critical').length],
          ],
        },
      },
      {
        heading: 'Worker compliance',
        table: {
          columns: ['Worker', 'Name', 'Zone', 'Scans', 'Non-compliant', 'Non-compl. days', 'Status'],
          rows: stats.map((s) => [s.worker.worker_id, s.worker.name, s.worker.assigned_zone, s.scans.length, s.nonCompliantScans.length, s.nonComplianceDays, s.worker.status || 'active']),
        },
      },
      alerts.length
        ? { heading: 'Alerts in period', table: { columns: ALERT_COLS, rows: alertRows(alerts) } }
        : { heading: 'Alerts in period', text: 'No alerts were recorded for this shift in the selected period.' },
      {
        heading: 'Latest gas readings for zones in use',
        table: {
          columns: ['Zone', 'Methane MQ4', 'CO MQ7', 'Smoke MQ2', 'Temp C', 'Flame'],
          rows: latestZoneReadings()
            .filter((z: any) => zonesInUse.has(z.zone_id))
            .map((z: any) => [z.zone_id, z.mq4, z.mq7, z.mq2, z.temperature, z.flame_detected ? 'YES' : 'no']),
        },
      },
    ],
  };
}

function statutoryRegister(since: number): { sections: ReportSection[]; scope: string } {
  const logs = db.ppe_entry_logs.filter((l) => inWindow(l.timestamp, since));
  const bad = logs.filter((l) => !l.compliant).sort((a, b) => +new Date(b.timestamp) - +new Date(a.timestamp));
  const perWorker = new Map<string, number>();
  for (const l of bad) perWorker.set(l.worker_id, (perWorker.get(l.worker_id) || 0) + 1);
  const repeat = [...perWorker.entries()].filter(([, n]) => n >= 2).sort((a, b) => b[1] - a[1]);

  return {
    scope: 'All workers, all shifts',
    sections: [
      {
        heading: 'Compliance totals',
        table: {
          columns: ['Measure', 'Value'],
          rows: [
            ['PPE entry scans', logs.length],
            ['Compliant scans', logs.length - bad.length],
            ['Non-compliant scans', bad.length],
            ['Compliance rate', `${logs.length ? Math.round(((logs.length - bad.length) / logs.length) * 100) : 100}%`],
            ['Workers with a violation', perWorker.size],
          ],
        },
      },
      bad.length
        ? {
            heading: 'Non-compliance register',
            table: {
              columns: ['Time', 'Worker', 'Name', 'Gate', 'Missing items', 'Note'],
              rows: bad.slice(0, 40).map((l) => [fmtTime(l.timestamp), l.worker_id, l.worker_name, l.gate_id || '-', missingItems(l).join(', ') || '-', l.incident_reason || '-']),
            },
          }
        : { heading: 'Non-compliance register', text: 'No non-compliant entry scans were recorded in the selected period.' },
      repeat.length
        ? {
            heading: 'Repeat offenders (two or more non-compliant scans)',
            table: { columns: ['Worker', 'Name', 'Non-compliant scans'], rows: repeat.map(([id, n]) => [id, db.workers.find((w) => w.worker_id === id)?.name || bad.find((l) => l.worker_id === id)?.worker_name || id, n]) },
          }
        : { heading: 'Repeat offenders (two or more non-compliant scans)', text: 'No worker has two or more non-compliant scans in the selected period.' },
      {
        heading: 'Basis of this register',
        text: 'Generated from PPE entry scans stored by MineOS. It supports, and does not replace, the official statutory register and its required signatures.',
      },
    ],
  };
}

function operationsSummary(since: number): { sections: ReportSection[]; scope: string } {
  const logs = db.ppe_entry_logs.filter((l) => inWindow(l.timestamp, since));
  const bad = logs.filter((l) => !l.compliant).length;
  const alerts = db.alerts.filter((a) => inWindow(a.timestamp, since));
  const byType = new Map<string, number>();
  for (const a of alerts) byType.set(a.type, (byType.get(a.type) || 0) + 1);
  const readings = db.environment_readings.filter((r) => inWindow(r.timestamp, since));
  const staff = db.user_roles.filter((r) => r.role !== 'mine_worker');

  return {
    scope: 'Entire mine',
    sections: [
      {
        heading: 'Headcount and compliance',
        table: {
          columns: ['Measure', 'Value'],
          rows: [
            ['Registered workers', db.workers.length],
            ['Active workers', db.workers.filter((w) => (w.status || 'active') === 'active').length],
            ['Safety officers and shift in charge', staff.length],
            ['PPE entry scans', logs.length],
            ['Non-compliant scans', bad],
            ['Compliance rate', `${logs.length ? Math.round(((logs.length - bad) / logs.length) * 100) : 100}%`],
          ],
        },
      },
      {
        heading: 'Alerts',
        table: {
          columns: ['Measure', 'Value'],
          rows: [
            ['Alerts in period', alerts.length],
            ['Critical', alerts.filter((a) => a.severity === 'critical').length],
            ['Warning', alerts.filter((a) => a.severity === 'warning').length],
            ['Unresolved', alerts.filter((a) => !a.resolved).length],
            ...[...byType.entries()].map(([t, n]) => [`Type: ${t}`, n]),
          ],
        },
      },
      {
        heading: 'Peak gas readings by zone (selected period)',
        table: {
          columns: ['Zone', 'Peak methane MQ4', 'Peak CO MQ7', 'Peak temp C', 'Readings'],
          rows: ZONES.map((z) => {
            const r = readings.filter((x) => x.zone_id === z);
            return [z, r.length ? Math.max(...r.map((x) => x.mq4)) : '-', r.length ? Math.max(...r.map((x) => x.mq7)) : '-', r.length ? Math.max(...r.map((x) => x.temperature)) : '-', r.length];
          }),
        },
      },
      {
        heading: 'Workers by zone',
        table: { columns: ['Zone', 'Workers'], rows: ZONES.map((z) => [z, db.workers.filter((w) => w.assigned_zone === z).length]) },
      },
    ],
  };
}

export function buildReport(viewer: Viewer, type: ReportType, period: Period, opts: { worker_id?: string; shift?: string } = {}): Report {
  if (!allowedReportTypes(viewer.role).includes(type)) {
    throw new ReportError(`The ${REPORT_TITLES[type]} is not available to the ${ROLE_LABEL[viewer.role] || viewer.role} role.`);
  }
  const since = periodStart(period);
  const body =
    type === 'individual_compliance'
      ? individual(viewer, since, opts.worker_id)
      : type === 'shift_safety_report'
        ? shiftReport(viewer, since, opts.shift)
        : type === 'ppe_compliance_statutory'
          ? statutoryRegister(since)
          : operationsSummary(since);

  return {
    id: crypto.randomUUID(),
    type,
    title: REPORT_TITLES[type],
    period,
    period_label: periodLabel(period),
    generated_at: new Date().toISOString(),
    prepared_by: { id: viewer.id, name: viewer.name, role: ROLE_LABEL[viewer.role] || viewer.role },
    scope: body.scope,
    sections: body.sections,
  };
}

// Compact plain-text rendering handed back to the model so it can summarise the report accurately.
export function reportToText(r: Report, maxRows = 12): string {
  const lines = [`${r.title} | scope: ${r.scope} | period: ${r.period_label}`];
  for (const s of r.sections) {
    lines.push(`## ${s.heading}`);
    if (s.text) lines.push(s.text);
    if (s.table) {
      lines.push(s.table.columns.join(' | '));
      for (const row of s.table.rows.slice(0, maxRows)) lines.push(row.join(' | '));
      if (s.table.rows.length > maxRows) lines.push(`(${s.table.rows.length - maxRows} more rows in the PDF)`);
    }
  }
  return lines.join('\n');
}

// Reports are kept briefly so the PDF endpoint can render exactly what the chat generated.
const store = new Map<string, { report: Report; ownerId: string; ownerRole: string }>();

export function saveReport(report: Report, viewer: Viewer) {
  store.set(report.id, { report, ownerId: viewer.id, ownerRole: viewer.role });
  if (store.size > 100) store.delete(store.keys().next().value as string);
}

export function getReportFor(id: string, ownerId: string, ownerRole: string): Report | null {
  const hit = store.get(id);
  return hit && hit.ownerId === ownerId && hit.ownerRole === ownerRole ? hit.report : null;
}
