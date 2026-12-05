import { usePoll } from './usePoll';
import { Period } from '../lib/report';

interface TeamResponse {
  metrics: { total_registered_workers: number; non_compliant_scans: number };
}

interface WorkersResponse {
  workers: Array<{ status: string }>;
}

// Present = workers marked active, Absent = inactive / on leave, Non-compliance = failed PPE scans in the period.
export function useTeamSummary(period: Period) {
  const team = usePoll<TeamResponse>(`/api/reports/summary?period=${period}`, 8000);
  const workers = usePoll<WorkersResponse>('/api/workers', 8000);

  const list = workers.data?.workers;
  const loaded = Boolean(team.data && list);
  return {
    loaded,
    present: list ? list.filter((w) => (w.status || 'active') === 'active').length : '–',
    absent: list ? list.filter((w) => (w.status || 'active') !== 'active').length : '–',
    nonCompliance: team.data ? team.data.metrics.non_compliant_scans : '–',
    error: team.error || workers.error,
  };
}
