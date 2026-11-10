import React, { useEffect, useRef, useState } from 'react';
import { useNavigate } from 'react-router-dom';
import { Period } from '../lib/report';
import { useAuth } from '../context/AuthContext';
import { apiSend, BACKEND_API_URL } from '../lib/config';

/* ---------- screen shells ---------- */

export const DarkScreen: React.FC<{ children: React.ReactNode; className?: string }> = ({ children, className = '' }) => (
  <div
    className={`relative mx-auto min-h-screen w-full max-w-[430px] px-[10px] pb-24 pt-5 text-white ${className}`}
    style={{ background: 'linear-gradient(to bottom, #223c49 64%, #8bb6ca)' }}
  >
    {children}
  </div>
);

export const LightScreen: React.FC<{ children: React.ReactNode }> = ({ children }) => (
  <div className="relative mx-auto min-h-screen w-full max-w-[430px] bg-[#b8e3e9] px-[11px] pb-24 pt-8 text-black">{children}</div>
);

export const BrandHeader: React.FC<{ title: string; onBack?: () => void }> = ({ title, onBack }) => (
  <div className="flex items-center gap-3 px-2">
    <img
      src="/assets/logo-mark.png"
      alt="Iron Minds"
      className={`h-[76px] w-[76px] object-contain ${onBack ? 'cursor-pointer' : ''}`}
      onClick={onBack}
    />
    <h1 className="text-[24px] font-bold leading-none text-[#fafafa]">{title}</h1>
  </div>
);

/* ---------- cards and controls ---------- */

export const GlassCard: React.FC<{ children: React.ReactNode; className?: string; radius?: number; plain?: boolean }> = ({
  children,
  className = '',
  radius = 40,
  plain,
}) =>
  plain ? (
    <div className={`bg-[#7a9ba0] ${className}`} style={{ borderRadius: radius }}>
      {children}
    </div>
  ) : (
  <div className="bg-[#fafafa]/70 p-[8px]" style={{ borderRadius: radius }}>
    <div className={`bg-[#4f7c82] p-5 ${className}`} style={{ borderRadius: radius - 8 }}>
      {children}
    </div>
  </div>
  );

export const YellowButton: React.FC<React.ButtonHTMLAttributes<HTMLButtonElement>> = ({ className = '', children, ...rest }) => (
  <button
    {...rest}
    className={`w-full rounded-[20px] bg-[#f7c863] py-3 text-[22px] font-bold text-black transition active:scale-[0.98] disabled:opacity-60 ${className}`}
  >
    {children}
  </button>
);

export const Pill: React.FC<React.ButtonHTMLAttributes<HTMLButtonElement> & { active?: boolean }> = ({
  active,
  className = '',
  children,
  ...rest
}) => (
  <button
    {...rest}
    className={`rounded-full bg-[#f7c863] px-4 py-1 text-[15px] text-black ${active ? 'font-bold' : 'font-normal'} ${className}`}
  >
    {children}
  </button>
);

/* Read-only value in a white pill (dashboard "Worker ID" / "Shift" boxes) */
export const ValueBox: React.FC<{ label?: string; value?: string; dark?: boolean }> = ({ label, value, dark }) => (
  <label className="block">
    {label && <span className={`mb-1 block text-[16px] ${dark ? 'text-white' : 'text-white'}`}>{label}</span>}
    <div className="flex h-[40px] items-center rounded-[15px] bg-[#fafafa] px-3 text-[15px] text-[#1a2a30]">
      <span className="truncate">{value || ' '}</span>
    </div>
  </label>
);

type FieldProps = {
  label: string;
  value: string;
  onChange?: (v: string) => void;
  type?: string;
  readOnly?: boolean;
  placeholder?: string;
  multiline?: boolean;
  required?: boolean;
};

export const Field: React.FC<FieldProps> = ({ label, value, onChange, type = 'text', readOnly, placeholder, multiline, required }) => {
  const cls = 'w-full rounded-[15px] bg-[#fafafa] px-3 text-[15px] text-[#1a2a30] outline-none focus:ring-2 focus:ring-[#f7c863]';
  return (
    <label className="block">
      <span className="mb-1 block text-[16px] text-white">{label}</span>
      {multiline ? (
        <textarea
          className={`${cls} h-[100px] resize-none py-2`}
          value={value}
          readOnly={readOnly}
          placeholder={placeholder}
          onChange={(e) => onChange?.(e.target.value)}
        />
      ) : (
        <input
          className={`${cls} h-[46px]`}
          type={type}
          value={value}
          readOnly={readOnly}
          required={required}
          placeholder={placeholder}
          onChange={(e) => onChange?.(e.target.value)}
        />
      )}
    </label>
  );
};

/* ---------- attendance & compliance summary ---------- */

const MONTHS = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];

const Calendar: React.FC = () => {
  const now = new Date();
  const first = new Date(now.getFullYear(), now.getMonth(), 1).getDay();
  const days = new Date(now.getFullYear(), now.getMonth() + 1, 0).getDate();
  const cells: Array<number | null> = [...Array(first).fill(null), ...Array.from({ length: days }, (_, i) => i + 1)];
  return (
    <div className="mt-3 rounded-[15px] bg-[#b8e3e9] p-3 text-black">
      <div className="mb-2 text-center text-[14px] font-bold">
        {MONTHS[now.getMonth()]} {now.getFullYear()}
      </div>
      <div className="grid grid-cols-7 gap-1 text-center text-[12px]">
        {['S', 'M', 'T', 'W', 'T', 'F', 'S'].map((d, i) => (
          <div key={i} className="font-bold text-[#055661]">
            {d}
          </div>
        ))}
        {cells.map((d, i) => (
          <div
            key={i}
            className={`rounded-md py-1 ${d === now.getDate() ? 'bg-[#f7c863] font-bold' : ''} ${d === null ? 'invisible' : ''}`}
          >
            {d ?? 0}
          </div>
        ))}
      </div>
    </div>
  );
};

export const SummaryPanel: React.FC<{
  present: number | string;
  absent: number | string;
  nonCompliance: number | string;
  period: Period;
  onPeriod: (p: Period) => void;
  onGenerate: () => void;
  loading?: boolean;
  light?: boolean;
}> = ({ present, absent, nonCompliance, period, onPeriod, onGenerate, loading, light }) => {
  const [showCalendar, setShowCalendar] = useState(false);
  return (
    <GlassCard radius={32} plain={light} className="!p-4">
      <h2 className="text-center text-[16px] font-bold text-white">Attendance &amp; Compliance Summary</h2>
      <div className={`mt-3 grid grid-cols-3 divide-x divide-black rounded-[15px] bg-[#b8e3e9] py-3 text-center text-black ${loading ? 'opacity-70' : ''}`}>
        <div>
          <div className="text-[13px] font-bold">Present</div>
          <div className="text-[28px] font-bold text-[#7be07b]">{present}</div>
        </div>
        <div>
          <div className="text-[13px] font-bold">Absent</div>
          <div className="text-[28px] font-bold text-[#d97a7a]">{absent}</div>
        </div>
        <div>
          <div className="text-[13px] font-bold">Non - Compliance</div>
          <div className="text-[28px] font-bold text-[#f0a53a]">{nonCompliance}</div>
        </div>
      </div>
      <div className="mt-4 flex items-center justify-around">
        {(['daily', 'weekly', 'monthly'] as Period[]).map((p) => (
          <Pill key={p} active={period === p} onClick={() => onPeriod(p)}>
            {p[0].toUpperCase() + p.slice(1)}
          </Pill>
        ))}
      </div>
      <div className="mt-3 flex items-center gap-3">
        <Pill active onClick={onGenerate} className="!text-[15px]">
          Generate Report
        </Pill>
        <button type="button" className="text-[14px] text-white underline-offset-2 hover:underline" onClick={() => setShowCalendar((v) => !v)}>
          show a calender
        </button>
      </div>
      {showCalendar && <Calendar />}
    </GlassCard>
  );
};

/* ---------- individual report search ---------- */

export const ReportSearch: React.FC<{
  placeholder?: string;
  onGenerate: (query: string) => Promise<string>;
  light?: boolean;
}> = ({ placeholder = 'search by id or name', onGenerate, light }) => {
  const [query, setQuery] = useState('');
  const [message, setMessage] = useState('');
  const [busy, setBusy] = useState(false);

  const run = async () => {
    if (!query.trim()) {
      setMessage('Enter a worker ID or name first.');
      return;
    }
    setBusy(true);
    try {
      setMessage(await onGenerate(query.trim()));
    } catch (err: any) {
      setMessage(err.message || 'Could not generate the report.');
    } finally {
      setBusy(false);
    }
  };

  return (
    <GlassCard radius={32} plain={light} className="!p-3">
      <div className="flex items-center gap-2 rounded-[12px] bg-[#b8e3e9] px-3 py-2 text-black">
        <svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2.5" strokeLinecap="round">
          <circle cx="11" cy="11" r="7" />
          <path d="M20 20l-4-4" />
        </svg>
        <input
          className="w-full bg-transparent text-[14px] outline-none placeholder:text-black/60"
          placeholder={placeholder}
          value={query}
          onChange={(e) => setQuery(e.target.value)}
          onKeyDown={(e) => e.key === 'Enter' && run()}
        />
      </div>
      <div className="mt-2 min-h-[84px] rounded-[12px] bg-[#b8e3e9] p-3 text-[14px] text-black">
        <div>generate individual report based on the filter</div>
        {message && <div className="mt-2 whitespace-pre-line text-[13px] font-medium text-[#055661]">{message}</div>}
      </div>
      <div className="mt-2 flex justify-end">
        <Pill active onClick={run} disabled={busy}>
          {busy ? 'Working…' : 'Generate Report'}
        </Pill>
      </div>
    </GlassCard>
  );
};

/* ---------- chatbot + footer ---------- */

interface ChatSource {
  ref: string;
  title: string;
  source: string;
}

interface ChatReport {
  id: string;
  title: string;
  period_label: string;
  scope: string;
}

interface ChatMessage {
  from: 'me' | 'bot';
  text: string;
  sources?: ChatSource[];
  report?: ChatReport | null;
  notice?: string;
}

const SUGGESTIONS: Record<string, string[]> = {
  mine_worker: ['Generate my compliance report', 'What PPE do I need at the gate?', 'How many non-compliance days do I have?'],
  shift_incharge: ['Prepare the shift safety report', 'Which workers on my shift have violations?', 'What are the methane alert limits?'],
  safety_officer: ['Generate the statutory PPE register for this month', 'Who are the repeat offenders?', 'Report for worker W001'],
  mine_manager: ['Generate the mine operations summary', 'Show recent critical alerts', 'How is the risk score calculated?'],
};

export const ChatbotWidget: React.FC = () => {
  const { user } = useAuth();
  const [open, setOpen] = useState(false);
  const [input, setInput] = useState('');
  const [busy, setBusy] = useState(false);
  const [log, setLog] = useState<ChatMessage[]>([
    { from: 'bot', text: 'Hi, I answer from the MineOS knowledge base and the records you are allowed to see, and I can generate standard reports as PDFs. Ask me something.' },
  ]);
  const endRef = useRef<HTMLDivElement>(null);

  useEffect(() => {
    endRef.current?.scrollIntoView({ block: 'end' });
  }, [log, busy, open]);

  if (!user) return null;

  const send = async (raw?: string) => {
    const q = (raw ?? input).trim();
    if (!q || busy) return;
    setInput('');
    setBusy(true);
    const history = log.map((m) => ({ from: m.from, text: m.text }));
    setLog((l) => [...l, { from: 'me', text: q }]);
    try {
      const r = await apiSend<{ answer: string; sources: ChatSource[]; report: ChatReport | null; notice?: string }>(
        '/api/chat',
        'POST',
        { role: user.role, user_id: user.id, message: q, history },
        60000
      );
      setLog((l) => [...l, { from: 'bot', text: r.answer, sources: r.sources, report: r.report, notice: r.notice }]);
    } catch (err: any) {
      setLog((l) => [...l, { from: 'bot', text: err.message || 'The assistant could not be reached.' }]);
    } finally {
      setBusy(false);
    }
  };

  const downloadPdf = async (report: ChatReport) => {
    try {
      const res = await fetch(`${BACKEND_API_URL}/api/chat/reports/${report.id}/pdf?role=${encodeURIComponent(user.role)}&user_id=${encodeURIComponent(user.id)}`);
      if (!res.ok) throw new Error((await res.json().catch(() => ({}))).error || 'Download failed');
      const url = URL.createObjectURL(await res.blob());
      const a = document.createElement('a');
      a.href = url;
      a.download = `${report.title.replace(/\s+/g, '_')}.pdf`;
      document.body.appendChild(a);
      a.click();
      a.remove();
      URL.revokeObjectURL(url);
    } catch (err: any) {
      setLog((l) => [...l, { from: 'bot', text: err.message || 'Could not download the PDF.' }]);
    }
  };

  return (
    <>
      {open && (
        <div className="fixed bottom-16 right-3 z-50 flex h-[480px] max-h-[75vh] w-[330px] max-w-[calc(100vw-24px)] flex-col overflow-hidden rounded-[24px] bg-[#fafafa] text-[#1a2a30] shadow-xl md:right-[calc(50%-203px)]">
          <div className="flex items-center justify-between bg-[#4f7c82] px-4 py-2 text-white">
            <span className="font-bold">Chatbot</span>
            <button onClick={() => setOpen(false)} aria-label="Close chatbot">
              ✕
            </button>
          </div>
          <div className="flex-1 space-y-2 overflow-y-auto p-3 text-[14px]">
            {log.map((m, i) => (
              <div key={i} className={`max-w-[92%] rounded-2xl px-3 py-2 ${m.from === 'me' ? 'ml-auto bg-[#f7c863]' : 'bg-[#b8e3e9]'}`}>
                <div className="whitespace-pre-line">{m.text}</div>
                {m.report && (
                  <button
                    onClick={() => downloadPdf(m.report!)}
                    className="mt-2 flex w-full items-center justify-between gap-2 rounded-xl bg-white px-3 py-2 text-left text-[13px] shadow-sm"
                  >
                    <span>
                      <span className="block font-bold">{m.report.title}</span>
                      <span className="block text-[11px] text-black/60">
                        {m.report.scope} · {m.report.period_label}
                      </span>
                    </span>
                    <span className="shrink-0 rounded-full bg-[#f7c863] px-3 py-1 text-[12px] font-bold">PDF</span>
                  </button>
                )}
                {m.sources && m.sources.length > 0 && (
                  <div className="mt-2 flex flex-wrap gap-1">
                    {m.sources.map((s) => (
                      <span key={s.ref} title={s.title} className="max-w-full truncate rounded-full bg-white/80 px-2 py-0.5 text-[11px]">
                        {s.ref} · {s.source === 'database' ? 'database' : 'document'}: {s.title}
                      </span>
                    ))}
                  </div>
                )}
                {m.notice && <div className="mt-1 text-[11px] italic text-black/60">{m.notice}</div>}
              </div>
            ))}
            {busy && <div className="max-w-[60%] rounded-2xl bg-[#b8e3e9] px-3 py-2 text-black/60">Looking through the records…</div>}
            {log.length === 1 && !busy && (
              <div className="flex flex-wrap gap-2 pt-1">
                {(SUGGESTIONS[user.role] || []).map((s) => (
                  <button key={s} onClick={() => send(s)} className="rounded-full border border-[#4f7c82]/40 bg-white px-3 py-1 text-left text-[12px]">
                    {s}
                  </button>
                ))}
              </div>
            )}
            <div ref={endRef} />
          </div>
          <div className="flex gap-2 border-t border-black/10 p-2">
            <input
              className="flex-1 rounded-full bg-[#eef3f4] px-3 py-2 text-[14px] outline-none"
              placeholder="Ask or request a report…"
              value={input}
              maxLength={1000}
              onChange={(e) => setInput(e.target.value)}
              onKeyDown={(e) => e.key === 'Enter' && send()}
            />
            <button className="rounded-full bg-[#f7c863] px-3 text-[14px] font-bold disabled:opacity-60" onClick={() => send()} disabled={busy}>
              Send
            </button>
          </div>
        </div>
      )}
      <button
        onClick={() => setOpen((v) => !v)}
        className="fixed bottom-4 right-3 z-50 rounded-full bg-[#f7c863] px-5 py-2 text-[16px] font-bold text-black shadow-md md:right-[calc(50%-203px)]"
      >
        Chatbot
      </button>
    </>
  );
};

export const ScreenFooter: React.FC<{ links?: Array<{ label: string; to: string }>; onDark?: boolean }> = ({ links = [], onDark }) => {
  const navigate = useNavigate();
  const { logout } = useAuth();
  return (
    <>
      <div className={`mt-6 flex items-center gap-4 px-2 text-[14px] ${onDark ? 'text-white/90' : 'text-black/80'}`}>
        {links.map((l) => (
          <button key={l.to} className="font-bold underline underline-offset-2" onClick={() => navigate(l.to)}>
            {l.label}
          </button>
        ))}
        <button
          className="underline underline-offset-2"
          onClick={() => {
            logout();
            navigate('/roles');
          }}
        >
          Log out
        </button>
      </div>
      <ChatbotWidget />
    </>
  );
};
