import { db, latestEnvironmentCache, latestHelmetCache, latestWearableCache } from '../routes/ingestion';

export type Period = 'daily' | 'weekly' | 'monthly' | 'all';

export interface Viewer {
  id: string;
  role: string;
  name: string;
  shift: string;
}

export const PERIODS: Period[] = ['daily', 'weekly', 'monthly', 'all'];

export const periodStart = (period: Period): number =>
  period === 'daily' ? Date.now() - 864e5 : period === 'weekly' ? Date.now() - 7 * 864e5 : period === 'monthly' ? Date.now() - 30 * 864e5 : 0;

export const periodLabel = (period: Period): string =>
  period === 'daily' ? 'last 24 hours' : period === 'weekly' ? 'last 7 days' : period === 'monthly' ? 'last 30 days' : 'all recorded data';

const shiftLabel = (shift: string): string => (shift.match(/shift\s+[abc]/i)?.[0] || shift).toLowerCase();

export function workersVisibleTo(viewer: Viewer): any[] {
  if (viewer.role === 'mine_worker') return db.workers.filter((w) => w.worker_id === viewer.id);
  if (viewer.role === 'shift_incharge') {
    const mine = shiftLabel(viewer.shift);
    return db.workers.filter((w) => shiftLabel(w.shift || '') === mine);
  }
  return db.workers;
}

export const canSeeWorker = (viewer: Viewer, workerId: string): boolean =>
  workersVisibleTo(viewer).some((w) => w.worker_id.toLowerCase() === workerId.toLowerCase());

export const missingItems = (log: any): string[] =>
  [!log.helmet && 'Helmet', !log.vest && 'Vest', !log.gloves && 'Gloves', !log.boots && 'Boots'].filter(Boolean) as string[];

const day = (iso: string) => new Date(iso).toISOString().slice(0, 10);

export interface WorkerStats {
  worker: any;
  scans: any[];
  compliantScans: number;
  nonCompliantScans: any[];
  daysWithCompliantScan: number;
  nonComplianceDays: number;
  lastNonCompliance: any | null;
  alerts: any[];
  wearable: any | null;
  helmetWorn: boolean | null;
}

export function workerStats(worker: any, since: number): WorkerStats {
  const scans = db.ppe_entry_logs.filter((l) => l.worker_id === worker.worker_id && new Date(l.timestamp).getTime() >= since);
  const nonCompliantScans = scans.filter((l) => !l.compliant);
  const sorted = [...nonCompliantScans].sort((a, b) => +new Date(b.timestamp) - +new Date(a.timestamp));
  return {
    worker,
    scans,
    compliantScans: scans.length - nonCompliantScans.length,
    nonCompliantScans,
    daysWithCompliantScan: new Set(scans.filter((l) => l.compliant).map((l) => day(l.timestamp))).size,
    nonComplianceDays: new Set(nonCompliantScans.map((l) => day(l.timestamp))).size,
    lastNonCompliance: sorted[0] || null,
    alerts: db.alerts.filter((a) => a.worker_id === worker.worker_id && new Date(a.timestamp).getTime() >= since),
    wearable: latestWearableCache[worker.worker_id] || null,
    helmetWorn: latestHelmetCache[worker.worker_id] ? Boolean(latestHelmetCache[worker.worker_id].helmet_worn) : null,
  };
}

export const latestZoneReadings = (): any[] => Object.values(latestEnvironmentCache).sort((a: any, b: any) => a.zone_id.localeCompare(b.zone_id));

export const stripEmoji = (s: string) => s.replace(/[\u{1F000}-\u{1FFFF}\u{2600}-\u{27BF}️]/gu, '').replace(/\s+/g, ' ').trim();

export const fmtTime = (iso: string) => new Date(iso).toISOString().replace('T', ' ').slice(0, 16) + ' UTC';
