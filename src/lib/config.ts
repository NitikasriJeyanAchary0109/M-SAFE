export const BACKEND_API_URL: string = import.meta.env.VITE_BACKEND_API_URL || 'http://localhost:3001';

export async function apiGet<T>(path: string): Promise<T> {
  const res = await fetch(`${BACKEND_API_URL}${path}`, { signal: AbortSignal.timeout(5000) });
  if (!res.ok) {
    const body = await res.json().catch(() => ({}));
    throw new Error(body.error || `Request failed (${res.status})`);
  }
  return res.json();
}

export async function apiSend<T>(path: string, method: 'POST' | 'PATCH', body: unknown, timeoutMs = 8000): Promise<T> {
  const res = await fetch(`${BACKEND_API_URL}${path}`, {
    method,
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify(body),
    signal: AbortSignal.timeout(timeoutMs),
  });
  const data = await res.json().catch(() => ({}));
  if (!res.ok) throw new Error(data.error || `Request failed (${res.status})`);
  return data as T;
}
