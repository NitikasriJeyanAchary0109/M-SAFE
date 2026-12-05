import fs from 'fs';
import path from 'path';
import { db } from '../../routes/ingestion';
import { Bm25Index, KnowledgeDoc, SearchHit } from './bm25';
import { fmtTime, latestZoneReadings, missingItems, stripEmoji, Viewer, workerStats, workersVisibleTo } from '../records';

const KNOWLEDGE_DIR = path.join(__dirname, '../../../knowledge');
const MAX_CHUNK_WORDS = 150;

let seedChunks: KnowledgeDoc[] | null = null;

const wordCount = (s: string) => s.split(/\s+/).filter(Boolean).length;

// Splits a markdown file on "## " headings, then packs paragraphs into chunks of about MAX_CHUNK_WORDS words.
function chunkMarkdown(file: string, raw: string): KnowledgeDoc[] {
  const title = raw.match(/^#\s+(.+)$/m)?.[1]?.trim() || file;
  const sections = raw.split(/^##\s+/m);
  const chunks: KnowledgeDoc[] = [];

  sections.forEach((section, si) => {
    const body = si === 0 ? section.replace(/^#\s+.+\n?/, '') : section;
    const heading = si === 0 ? '' : body.split('\n')[0].trim();
    const text = si === 0 ? body : body.split('\n').slice(1).join('\n');
    const paragraphs = text.split(/\n\s*\n/).map((p) => p.trim()).filter(Boolean);
    if (!paragraphs.length) return;

    let current: string[] = [];
    let words = 0;
    const flush = () => {
      if (!current.length) return;
      chunks.push({
        id: `${file}#${chunks.length}`,
        title: heading ? `${title} - ${heading}` : title,
        source: 'document',
        text: current.join('\n\n'),
      });
      current = [];
      words = 0;
    };

    for (const p of paragraphs) {
      const w = wordCount(p);
      if (words + w > MAX_CHUNK_WORDS) flush();
      current.push(p);
      words += w;
    }
    flush();
  });

  return chunks;
}

export function loadSeedChunks(force = false): KnowledgeDoc[] {
  if (seedChunks && !force) return seedChunks;
  seedChunks = [];
  try {
    for (const file of fs.readdirSync(KNOWLEDGE_DIR).filter((f) => f.endsWith('.md')).sort()) {
      seedChunks.push(...chunkMarkdown(file, fs.readFileSync(path.join(KNOWLEDGE_DIR, file), 'utf8')));
    }
  } catch (err: any) {
    console.warn('⚠️ [RAG] Could not read knowledge folder:', err.message);
  }
  console.log(`📚 [RAG] Loaded ${seedChunks.length} knowledge chunks from ${KNOWLEDGE_DIR}`);
  return seedChunks;
}

// Live records turned into short documents so they can be retrieved like any other passage.
// Only records the viewer is allowed to see are included.
export function buildDatabaseDocs(viewer: Viewer): KnowledgeDoc[] {
  const docs: KnowledgeDoc[] = [];
  const isWorker = viewer.role === 'mine_worker';

  for (const w of workersVisibleTo(viewer)) {
    const all = workerStats(w, 0);
    const month = workerStats(w, Date.now() - 30 * 864e5);
    const v = all.wearable;
    const last = all.lastNonCompliance;
    docs.push({
      id: `db-worker-${w.worker_id}`,
      title: `Worker record ${w.worker_id} ${w.name}`,
      source: 'database',
      text: [
        `Worker ${w.worker_id}, name ${w.name}. Shift: ${w.shift}. Zone: ${w.assigned_zone}. Status: ${w.status || 'active'}. RFID tag ${w.rfid_tag}.`,
        `PPE entry scans, all records: ${all.scans.length} total, ${all.compliantScans} compliant, ${all.nonCompliantScans.length} non-compliant. Days with a compliant entry scan: ${all.daysWithCompliantScan}. Non-compliance days: ${all.nonComplianceDays}.`,
        `PPE entry scans, last 30 days: ${month.scans.length} total, ${month.nonCompliantScans.length} non-compliant. Non-compliance days in last 30 days: ${month.nonComplianceDays}.`,
        last ? `Last non-compliance: ${fmtTime(last.timestamp)}, missing ${missingItems(last).join(', ') || 'gear'}${last.incident_reason ? ` (${last.incident_reason})` : ''}.` : 'No non-compliant scans on record.',
        v
          ? `Latest vitals: heart rate ${v.heart_rate} bpm, SpO2 ${v.spo2} percent, fall detected ${v.mpu6050?.fall_detected ? 'yes' : 'no'}, SOS ${v.sos_triggered ? 'active' : 'not active'}, recorded ${fmtTime(v.timestamp)}.`
          : 'No wearable reading on record.',
        all.helmetWorn === null ? '' : `Helmet currently worn: ${all.helmetWorn ? 'yes' : 'no'}.`,
        `Alerts on record for this worker: ${all.alerts.length}.`,
      ]
        .filter(Boolean)
        .join(' '),
    });
  }

  for (const z of latestZoneReadings()) {
    const status = z.flame_detected || z.mq4 > 380 || z.mq7 > 180 ? 'critical' : z.mq4 > 250 || z.mq2 > 400 || z.temperature > 44 ? 'warning' : 'safe';
    docs.push({
      id: `db-zone-${z.zone_id}`,
      title: `Latest gas reading ${z.zone_id}`,
      source: 'database',
      text: `${z.zone_id} latest reading at ${fmtTime(z.timestamp)}: methane MQ4 ${z.mq4} ppm, carbon monoxide MQ7 ${z.mq7} ppm, smoke MQ2 ${z.mq2} ppm, flammable gas MQ9 ${z.mq9}, air quality MQ135 ${z.mq135}, temperature ${z.temperature} degrees Celsius, flame ${z.flame_detected ? 'detected' : 'not detected'}. Status label: ${status}.`,
    });
  }

  if (!isWorker) {
    const visibleIds = new Set(workersVisibleTo(viewer).map((w) => w.worker_id));
    const alerts = db.alerts
      .filter((a) => viewer.role !== 'shift_incharge' || !a.worker_id || visibleIds.has(a.worker_id))
      .slice(0, 15)
      .map((a) => `${fmtTime(a.timestamp)} ${a.severity} ${a.type}${a.worker_id ? ` worker ${a.worker_id}` : ''}${a.zone_id ? ` ${a.zone_id}` : ''}${a.resolved ? ' resolved' : ' open'}: ${stripEmoji(a.message)}`);
    docs.push({
      id: 'db-alerts',
      title: 'Recent alerts register',
      source: 'database',
      text: alerts.length ? `Most recent alerts, newest first. ${alerts.join(' | ')}` : 'There are no alerts on record.',
    });

    const workers = workersVisibleTo(viewer);
    const stats = workers.map((w) => workerStats(w, 0));
    const scans = stats.reduce((n, s) => n + s.scans.length, 0);
    const bad = stats.reduce((n, s) => n + s.nonCompliantScans.length, 0);
    docs.push({
      id: 'db-summary',
      title: 'Mine summary statistics',
      source: 'database',
      text: `Registered workers in scope: ${workers.length}. PPE entry scans on record: ${scans}, non-compliant ${bad}, compliance rate ${scans ? Math.round(((scans - bad) / scans) * 100) : 100} percent. Alerts on record: ${db.alerts.length}, of which ${db.alerts.filter((a) => a.severity === 'critical').length} critical and ${db.alerts.filter((a) => !a.resolved).length} unresolved.`,
    });
  }

  return docs;
}

export interface Retrieval {
  hits: SearchHit[];
  topScore: number;
}

export function retrieve(viewer: Viewer, query: string, k = 6): Retrieval {
  const docs = [...loadSeedChunks(), ...buildDatabaseDocs(viewer)];
  const hits = new Bm25Index(docs).search(query, k);
  return { hits, topScore: hits[0]?.score || 0 };
}
