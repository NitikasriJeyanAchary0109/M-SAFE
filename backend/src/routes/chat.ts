import { Router, Request, Response } from 'express';
import Anthropic from '@anthropic-ai/sdk';
import { profileOf, db } from './ingestion';
import { retrieve } from '../services/rag/knowledge';
import { tokenize } from '../services/rag/bm25';
import { Period, PERIODS, Viewer, workersVisibleTo } from '../services/records';
import {
  buildReport,
  DEFAULT_REPORT,
  getReportFor,
  Report,
  ReportError,
  reportToText,
  REPORT_TITLES,
  REPORT_TYPES,
  ReportType,
  saveReport,
} from '../services/standardReports';
import { renderReportPdf } from '../services/reportPdf';

const router = Router();

const MODEL = process.env.ANTHROPIC_MODEL || 'claude-opus-5-5';
// Created on first use so the key is read after dotenv has loaded
let cachedClient: Anthropic | null = null;
const getClient = (): Anthropic | null => {
  if (!process.env.ANTHROPIC_API_KEY) return null;
  return (cachedClient ??= new Anthropic());
};

const NOT_FOUND =
  'I could not find that in the MineOS records. I can only answer from the MineOS knowledge base and the stored worker, alert and gas data you are allowed to see. Please ask your Shift In Charge or Safety Officer.';

const SYSTEM_PROMPT = `You are the MineOS assistant for an underground coal mine.

Answer ONLY from the CONTEXT passages supplied with the user's question. They hold enterprise documents and live database records. Do not use outside knowledge and never guess numbers, dates, names or rules. If the context does not contain the answer, say you could not find it in the MineOS records and suggest asking the Shift In Charge or Safety Officer.

Cite the passages you used as [S1], [S2] after the sentence they support.

When the user asks to generate, prepare, create, submit or export a report, call the generate_report tool instead of writing the report yourself. Choose the report type that fits the request, and when none is named use the default for the user's role. After the tool returns, summarise the key figures in two or three sentences and tell the user the PDF is ready to download. Report figures come only from the tool result.

Keep answers short and plain. The user's role limits what data you can see; if they ask for something outside it, say it is outside their access.`;

const REPORT_TOOL: Anthropic.Tool = {
  name: 'generate_report',
  description:
    'Generate a standard MineOS report from the stored database records for the signed-in user and prepare it as a downloadable PDF. Types: individual_compliance (one worker attendance and PPE compliance), shift_safety_report (one shift), ppe_compliance_statutory (PPE compliance register with non-compliance and repeat offenders), mine_operations_summary (whole-mine summary). Not every role may generate every type.',
  input_schema: {
    type: 'object',
    properties: {
      report_type: { type: 'string', enum: REPORT_TYPES, description: 'Which standard report to generate.' },
      period: { type: 'string', enum: PERIODS, description: 'Time window: daily (24h), weekly (7 days), monthly (30 days) or all recorded data.' },
      worker_id: { type: 'string', description: 'Worker ID such as W001. Only for individual_compliance when reporting on a named worker.' },
      shift: { type: 'string', description: 'Shift name such as "Shift A". Only for shift_safety_report when the user names a shift.' },
    },
    required: ['report_type', 'period'],
    additionalProperties: false,
  },
  strict: true,
};

interface ChatReply {
  answer: string;
  mode: 'llm' | 'retrieval';
  notice?: string;
  sources: Array<{ ref: string; title: string; source: string }>;
  report: { id: string; title: string; type: ReportType; period_label: string; scope: string } | null;
}

const reportCard = (r: Report) => ({ id: r.id, title: r.title, type: r.type, period_label: r.period_label, scope: r.scope });

// ---------- offline fallback (no model key, or the model call failed) ----------

function detectPeriod(msg: string): Period {
  if (/\b(today|daily|24 ?h|last day)\b/i.test(msg)) return 'daily';
  if (/\b(week|weekly|7 days)\b/i.test(msg)) return 'weekly';
  if (/\b(month|monthly|30 days)\b/i.test(msg)) return 'monthly';
  return 'all';
}

// The type the user explicitly asked for, or the default for their role when they named none.
// A type their role may not have is returned as asked, so buildReport can refuse it clearly.
function detectReportType(msg: string, role: string): ReportType {
  if (/\b(statutory|dgms|form iv|register|ppe compliance)\b/i.test(msg)) return 'ppe_compliance_statutory';
  if (/\b(mine operations|operations summary|mine summary|overall|whole mine|entire mine)\b/i.test(msg)) return 'mine_operations_summary';
  if (/\bshift\b/i.test(msg)) return 'shift_safety_report';
  if (/\b(individual|worker|my|me)\b/i.test(msg) || /\b(W\d{3}|WM-\d{4})\b/i.test(msg)) return 'individual_compliance';
  return DEFAULT_REPORT[role];
}

function offlineReply(viewer: Viewer, message: string, notice?: string): ChatReply {
  if (/\b(report|generate|prepare|submit|export|pdf|register)\b/i.test(message)) {
    const type = detectReportType(message, viewer.role);
    const idMatch = message.match(/\b(W\d{3}|WM-\d{4})\b/i)?.[0];
    const named = workersVisibleTo(viewer).find((w) => message.toLowerCase().includes(String(w.name).toLowerCase().split(' ')[0]) && String(w.name).length > 2);
    try {
      const report = buildReport(viewer, type, detectPeriod(message), { worker_id: idMatch || named?.worker_id });
      saveReport(report, viewer);
      return {
        answer: `I generated the ${report.title} (${report.scope}, ${report.period_label}). It has ${report.sections.length} sections and is ready to download as a PDF.`,
        mode: 'retrieval',
        notice,
        sources: [],
        report: reportCard(report),
      };
    } catch (err: any) {
      if (err instanceof ReportError) return { answer: err.message, mode: 'retrieval', notice, sources: [], report: null };
      throw err;
    }
  }

  const { hits, topScore } = retrieve(viewer, message, 4);
  if (!hits.length || topScore < 1.2) return { answer: NOT_FOUND, mode: 'retrieval', notice, sources: [], report: null };

  const sources = hits.map((h, i) => ({ ref: `S${i + 1}`, title: h.doc.title, source: h.doc.source }));
  // Quote the paragraph of each passage that shares the most words with the question
  const q = new Set(tokenize(message));
  const bestParagraph = (text: string) => {
    const paras = text.split('\n\n');
    const overlap = (p: string) => tokenize(p).filter((t) => q.has(t)).length;
    return paras.reduce((best, p) => (overlap(p) > overlap(best) ? p : best), paras[0]);
  };
  const answer = hits.map((h, i) => `${bestParagraph(h.doc.text)} [S${i + 1}]`).join('\n\n');
  return { answer: `From the MineOS records:\n\n${answer}`, mode: 'retrieval', notice, sources, report: null };
}

// ---------- model-backed reply ----------

async function llmReply(viewer: Viewer, message: string, history: Array<{ from: string; text: string }>): Promise<ChatReply> {
  const { hits } = retrieve(viewer, message, 8);
  const sources = hits.map((h, i) => ({ ref: `S${i + 1}`, title: h.doc.title, source: h.doc.source }));
  const context = hits.length
    ? hits.map((h, i) => `[S${i + 1}] ${h.doc.title} (${h.doc.source})\n${h.doc.text}`).join('\n\n')
    : '(no matching passages)';

  const messages: Anthropic.MessageParam[] = history
    .slice(-6)
    .filter((m) => m.text && (m.from === 'me' || m.from === 'bot'))
    .map((m) => ({ role: m.from === 'me' ? ('user' as const) : ('assistant' as const), content: m.text }));
  // The API needs the first turn to be a user turn
  while (messages.length && messages[0].role !== 'user') messages.shift();
  messages.push({
    role: 'user',
    content: `Signed-in user: ${viewer.name}, ${viewer.role}, ID ${viewer.id}, shift ${viewer.shift || 'n/a'}.\n\nCONTEXT:\n${context}\n\nQUESTION: ${message}`,
  });

  let report: Report | null = null;

  for (let round = 0; round < 3; round++) {
    const res = await getClient()!.messages.create({
      model: MODEL,
      max_tokens: 2048,
      system: SYSTEM_PROMPT,
      tools: [REPORT_TOOL],
      output_config: { effort: 'low' },
      messages,
    });

    if (res.stop_reason === 'refusal') throw new Error('model declined to answer');

    if (res.stop_reason !== 'tool_use') {
      const text = res.content.filter((b): b is Anthropic.TextBlock => b.type === 'text').map((b) => b.text).join('\n').trim();
      const used = sources.filter((s) => text.includes(`[${s.ref}]`));
      return { answer: text || NOT_FOUND, mode: 'llm', sources: used, report: report ? reportCard(report) : null };
    }

    messages.push({ role: 'assistant', content: res.content });
    const results: Anthropic.ToolResultBlockParam[] = [];
    for (const block of res.content) {
      if (block.type !== 'tool_use') continue;
      try {
        if (block.name !== 'generate_report') throw new ReportError(`Unknown tool ${block.name}.`);
        const input = block.input as { report_type: ReportType; period: Period; worker_id?: string; shift?: string };
        report = buildReport(viewer, input.report_type, input.period, { worker_id: input.worker_id, shift: input.shift });
        saveReport(report, viewer);
        results.push({ type: 'tool_result', tool_use_id: block.id, content: reportToText(report) });
      } catch (err: any) {
        if (!(err instanceof ReportError)) throw err;
        results.push({ type: 'tool_result', tool_use_id: block.id, content: err.message, is_error: true });
      }
    }
    // All results go back together in a single user turn
    messages.push({ role: 'user', content: results });
  }

  throw new Error('tool loop did not finish');
}

// ---------- routes ----------

function viewerFrom(role: unknown, id: unknown): Viewer | null {
  const p = profileOf(String(role || ''), String(id || ''));
  return p ? { id: p.id, role: p.role, name: p.name, shift: p.shift } : null;
}

router.post('/', async (req: Request, res: Response): Promise<void> => {
  const { role, user_id, message, history } = req.body || {};
  const viewer = viewerFrom(role, user_id);
  if (!viewer) {
    res.status(401).json({ error: 'Unknown user. Sign in again.' });
    return;
  }
  const text = String(message || '').trim();
  if (!text) {
    res.status(400).json({ error: 'message is required' });
    return;
  }
  if (text.length > 1000) {
    res.status(400).json({ error: 'message is too long (max 1000 characters)' });
    return;
  }

  try {
    if (!getClient()) {
      res.json(offlineReply(viewer, text, 'No ANTHROPIC_API_KEY is set on the server, so answers are quoted directly from the records.'));
      return;
    }
    try {
      res.json(await llmReply(viewer, text, Array.isArray(history) ? history : []));
    } catch (err: any) {
      const reason = err instanceof Anthropic.APIError ? `model error ${err.status}` : err.message;
      console.error('❌ [Chat] Model call failed, using retrieval fallback:', reason);
      res.json(offlineReply(viewer, text, 'The language model is unavailable right now, so this answer is quoted directly from the records.'));
    }
  } catch (err: any) {
    console.error('❌ [Chat] error:', err);
    res.status(500).json({ error: 'The assistant hit an unexpected error.' });
  }
});

router.get('/reports/:id/pdf', async (req: Request, res: Response): Promise<void> => {
  const viewer = viewerFrom(req.query.role, req.query.user_id);
  const report = viewer ? getReportFor(String(req.params.id), viewer.id, viewer.role) : null;
  if (!report) {
    res.status(404).json({ error: 'Report not found or not yours. Generate it again.' });
    return;
  }
  try {
    const pdf = await renderReportPdf(report);
    res.setHeader('Content-Type', 'application/pdf');
    res.setHeader('Content-Disposition', `attachment; filename="MineOS_${report.type}_${report.period}.pdf"`);
    res.send(pdf);
  } catch (err: any) {
    console.error('❌ [Chat] PDF error:', err);
    res.status(500).json({ error: 'Could not render the PDF.' });
  }
});

router.get('/status', (_req: Request, res: Response) => {
  res.json({ mode: getClient() ? 'llm' : 'retrieval', model: getClient() ? MODEL : null, report_types: REPORT_TITLES, workers: db.workers.length });
});

export default router;
