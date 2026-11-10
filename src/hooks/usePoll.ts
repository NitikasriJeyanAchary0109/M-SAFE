import { useEffect, useState } from 'react';
import { apiGet } from '../lib/config';

// Fetches `path` now and then every `intervalMs`; pass null to pause.
export function usePoll<T>(path: string | null, intervalMs: number) {
  const [data, setData] = useState<T | null>(null);
  const [error, setError] = useState<string | null>(null);

  useEffect(() => {
    if (!path) return;
    let alive = true;

    const load = async () => {
      try {
        const next = await apiGet<T>(path);
        if (alive) {
          setData(next);
          setError(null);
        }
      } catch (err: any) {
        if (alive) setError(err.message || 'Request failed');
      }
    };

    load();
    const timer = setInterval(load, intervalMs);
    return () => {
      alive = false;
      clearInterval(timer);
    };
  }, [path, intervalMs]);

  return { data, error };
}
