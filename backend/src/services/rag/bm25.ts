export interface KnowledgeDoc {
  id: string;
  title: string;
  source: 'document' | 'database';
  text: string;
}

export interface SearchHit {
  doc: KnowledgeDoc;
  score: number;
}

const STOPWORDS = new Set(
  'a an and are as at be by for from has have how i in is it its me my of on or our so that the their them there these they this to was we were what when where which who why will with you your do does did can could should would about any all into than then also please tell show give'.split(
    ' '
  )
);

// Lowercases, keeps IDs like "wm-8492" whole and also as parts, drops stopwords, folds simple plurals.
export function tokenize(text: string): string[] {
  const out: string[] = [];
  const words = text.toLowerCase().match(/[a-z0-9]+(?:-[a-z0-9]+)*/g) || [];
  for (const w of words) {
    const parts = w.includes('-') ? [w, ...w.split('-')] : [w];
    for (let p of parts) {
      if (!p || STOPWORDS.has(p)) continue;
      if (p.length > 3 && p.endsWith('ies')) p = p.slice(0, -3) + 'y';
      else if (p.length > 3 && p.endsWith('s') && !p.endsWith('ss')) p = p.slice(0, -1);
      out.push(p);
    }
  }
  return out;
}

const K1 = 1.5;
const B = 0.75;

export class Bm25Index {
  private docTokens: string[][];
  private termFreq: Array<Map<string, number>>;
  private docFreq = new Map<string, number>();
  private avgLen: number;

  constructor(private docs: KnowledgeDoc[]) {
    this.docTokens = docs.map((d) => tokenize(`${d.title} ${d.title} ${d.text}`));
    this.termFreq = this.docTokens.map((tokens) => {
      const tf = new Map<string, number>();
      for (const t of tokens) tf.set(t, (tf.get(t) || 0) + 1);
      return tf;
    });
    for (const tf of this.termFreq) for (const term of tf.keys()) this.docFreq.set(term, (this.docFreq.get(term) || 0) + 1);
    const total = this.docTokens.reduce((n, t) => n + t.length, 0);
    this.avgLen = docs.length ? total / docs.length : 1;
  }

  search(query: string, k = 6): SearchHit[] {
    const terms = Array.from(new Set(tokenize(query)));
    const n = this.docs.length;
    const hits: SearchHit[] = [];

    this.docs.forEach((doc, i) => {
      const tf = this.termFreq[i];
      const len = this.docTokens[i].length || 1;
      let score = 0;
      for (const term of terms) {
        const f = tf.get(term);
        if (!f) continue;
        const df = this.docFreq.get(term) || 0;
        const idf = Math.log(1 + (n - df + 0.5) / (df + 0.5));
        score += idf * ((f * (K1 + 1)) / (f + K1 * (1 - B + (B * len) / this.avgLen)));
      }
      if (score > 0) hits.push({ doc, score });
    });

    return hits.sort((a, b) => b.score - a.score).slice(0, k);
  }
}
