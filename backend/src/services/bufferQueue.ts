/**
 * ==============================================================================
 * UNDERGROUND CONNECTIVITY BUFFER & RETRY QUEUE
 * ==============================================================================
 * 
 * ARCHITECTURAL SPECIFICATION & CONNECTIVITY NOTE:
 * Underground coal mine shafts experience intermittent RF/LoRa link dropouts due to
 * geological strata, longwall shields, and heavy machinery interference.
 * 
 * SENSOR/JETSON EDGE RESPONSIBILITY:
 * 1. Sensor nodes (ESP32) and NVIDIA Jetson edge gateways MUST maintain an in-memory
 *    ring buffer (or SQLite/Flash ring buffer) of unsent readings when HTTP/LoRa POSTs fail.
 * 2. On network re-establishment, buffered readings must be flushed in batch chronologically
 *    preserving their original ISO-8601 timestamps.
 * 
 * BACKEND QUEUE HANDLER:
 * Rows whose Supabase insert fails are queued here (see persistRow in routes/ingestion.ts)
 * and re-sent in chronological order by a background retry loop. The queue is in-memory,
 * so it survives cloud outages but not a server restart.
 */

export interface QueuedPayload {
  id: string;
  endpoint: string;
  payload: any;
  retryCount: number;
  addedAt: number;
}

export type QueueSender = (item: QueuedPayload) => Promise<boolean>;

const MAX_RETRIES = 5;
const RETRY_INTERVAL_MS = 10_000;

class IngestionBufferQueue {
  private queue: QueuedPayload[] = [];
  private maxQueueSize = 1000;
  private isFlushing = false;
  private timer: NodeJS.Timeout | null = null;

  public enqueue(endpoint: string, payload: any): void {
    if (this.queue.length >= this.maxQueueSize) {
      console.warn('⚠️ [BufferQueue] Queue limit reached; dropping oldest buffered telemetry packet.');
      this.queue.shift();
    }

    const item: QueuedPayload = {
      id: `${Date.now()}-${Math.random().toString(36).substring(2, 7)}`,
      endpoint,
      payload,
      retryCount: 0,
      addedAt: Date.now(),
    };

    this.queue.push(item);
    console.log(`📦 [BufferQueue] Buffered item (${item.id}) for endpoint ${endpoint}. Queue size: ${this.queue.length}`);
  }

  public getQueueLength(): number {
    return this.queue.length;
  }

  public flushAll(): QueuedPayload[] {
    const items = [...this.queue];
    this.queue = [];
    return items;
  }

  /**
   * Re-sends buffered items oldest-first. Items that still fail go back on the queue
   * until MAX_RETRIES is reached, after which they are dropped with a warning.
   */
  public async retryAll(send: QueueSender): Promise<void> {
    if (this.isFlushing || this.queue.length === 0) return;
    this.isFlushing = true;

    try {
      const pending = this.flushAll();
      const failed: QueuedPayload[] = [];

      for (const item of pending) {
        let ok = false;
        try {
          ok = await send(item);
        } catch {
          ok = false;
        }

        if (ok) continue;

        item.retryCount += 1;
        if (item.retryCount >= MAX_RETRIES) {
          console.warn(`⚠️ [BufferQueue] Dropping ${item.id} for ${item.endpoint} after ${MAX_RETRIES} failed retries.`);
        } else {
          failed.push(item);
        }
      }

      // Anything enqueued while flushing is newer, so put the failed (older) items first.
      this.queue = [...failed, ...this.queue];
      if (pending.length > failed.length) {
        console.log(`✅ [BufferQueue] Synced ${pending.length - failed.length} buffered item(s). Remaining: ${this.queue.length}`);
      }
    } finally {
      this.isFlushing = false;
    }
  }

  public startAutoRetry(send: QueueSender): void {
    if (this.timer) return;
    this.timer = setInterval(() => void this.retryAll(send), RETRY_INTERVAL_MS);
    this.timer.unref();
  }
}

export const bufferQueue = new IngestionBufferQueue();
