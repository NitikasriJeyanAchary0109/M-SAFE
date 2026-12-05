import PDFDocument from 'pdfkit';
import { Report } from './standardReports';

const MARGIN = 48;
const INK = '#14232b';
const BRAND = '#223c49';
const SOFT = '#e6eef0';

export function renderReportPdf(report: Report): Promise<Buffer> {
  return new Promise((resolve, reject) => {
    const doc = new PDFDocument({ size: 'A4', margin: MARGIN, bufferPages: true, info: { Title: report.title, Author: 'MineOS', Subject: report.scope } });
    const chunks: Buffer[] = [];
    doc.on('data', (c: Buffer) => chunks.push(c));
    doc.on('end', () => resolve(Buffer.concat(chunks)));
    doc.on('error', reject);

    const width = doc.page.width - MARGIN * 2;
    const bottom = () => doc.page.height - MARGIN - 28;

    // Header band
    doc.rect(0, 0, doc.page.width, 64).fill(BRAND);
    doc.fillColor('#ffffff').font('Helvetica-Bold').fontSize(16).text('IRON MINDS', MARGIN, 20, { continued: true }).font('Helvetica').text('  MineOS safety report');
    doc.fillColor(INK).font('Helvetica-Bold').fontSize(20).text(report.title, MARGIN, 88, { width });

    doc.moveDown(0.4).font('Helvetica').fontSize(10).fillColor('#44565e');
    doc.text(`Scope: ${report.scope}`);
    doc.text(`Period: ${report.period_label}`);
    doc.text(`Generated: ${new Date(report.generated_at).toISOString().replace('T', ' ').slice(0, 16)} UTC`);
    doc.text(`Prepared by: ${report.prepared_by.name} (${report.prepared_by.role}, ID ${report.prepared_by.id})`);
    doc.moveDown(0.8);

    const ensure = (h: number) => {
      if (doc.y + h > bottom()) doc.addPage();
    };

    const drawTable = (columns: string[], rows: Array<Array<string | number>>) => {
      // Column widths follow the longest text in each column, within sensible limits.
      const longest = columns.map((c, i) => Math.min(40, Math.max(c.length + 2, ...rows.map((r) => String(r[i] ?? '').length), 6)));
      const sum = longest.reduce((a, b) => a + b, 0);
      const widths = longest.map((l) => (l / sum) * width);
      const pad = 4;

      const drawRow = (cells: Array<string | number>, header: boolean) => {
        doc.font(header ? 'Helvetica-Bold' : 'Helvetica').fontSize(8.5);
        const heights = cells.map((c, i) => doc.heightOfString(String(c ?? ''), { width: widths[i] - pad * 2 }));
        const h = Math.max(...heights) + pad * 2;
        ensure(h);
        const y = doc.y;
        if (header) doc.rect(MARGIN, y, width, h).fill(SOFT);
        let x = MARGIN;
        cells.forEach((c, i) => {
          doc.fillColor(INK).text(String(c ?? ''), x + pad, y + pad, { width: widths[i] - pad * 2 });
          x += widths[i];
        });
        doc.moveTo(MARGIN, y + h).lineTo(MARGIN + width, y + h).strokeColor('#c9d3d6').lineWidth(0.5).stroke();
        doc.y = y + h;
      };

      drawRow(columns, true);
      if (!rows.length) drawRow(['No records'].concat(columns.slice(1).map(() => '')), false);
      rows.forEach((r) => drawRow(r, false));
    };

    for (const section of report.sections) {
      ensure(60);
      doc.moveDown(0.6).font('Helvetica-Bold').fontSize(12).fillColor(BRAND).text(section.heading, MARGIN, doc.y, { width });
      doc.moveDown(0.3);
      if (section.text) doc.font('Helvetica').fontSize(10).fillColor(INK).text(section.text, MARGIN, doc.y, { width });
      if (section.table) drawTable(section.table.columns, section.table.rows);
    }

    // Sign-off block
    ensure(110);
    doc.moveDown(1.5).font('Helvetica-Bold').fontSize(11).fillColor(BRAND).text('Sign-off', MARGIN, doc.y);
    doc.moveDown(0.4).font('Helvetica').fontSize(10).fillColor(INK);
    doc.text(`Prepared by: ${report.prepared_by.name}, ${report.prepared_by.role} (ID ${report.prepared_by.id})`);
    doc.moveDown(1.2).text('Reviewed by: ______________________________    Date: ______________');
    doc.moveDown(1.2).text('Signature: ________________________________');

    // Footer with page numbers on every page
    const range = doc.bufferedPageRange();
    for (let i = range.start; i < range.start + range.count; i++) {
      doc.switchToPage(i);
      // Writing inside the bottom margin would otherwise make pdfkit start a new, blank page
      doc.page.margins.bottom = 0;
      doc.font('Helvetica').fontSize(8).fillColor('#6b7c83');
      doc.text(`MineOS - generated from stored records - page ${i + 1} of ${range.count}`, MARGIN, doc.page.height - MARGIN + 6, { width, align: 'center', lineBreak: false });
    }

    doc.end();
  });
}
