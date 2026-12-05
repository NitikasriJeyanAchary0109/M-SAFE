package com.msafe.reporting;

import com.lowagie.text.Document;
import com.lowagie.text.Element;
import com.lowagie.text.Font;
import com.lowagie.text.FontFactory;
import com.lowagie.text.PageSize;
import com.lowagie.text.Paragraph;
import com.lowagie.text.Phrase;
import com.lowagie.text.pdf.PdfPCell;
import com.lowagie.text.pdf.PdfPTable;
import com.lowagie.text.pdf.PdfPageEventHelper;
import com.lowagie.text.pdf.PdfWriter;
import java.awt.Color;
import java.io.ByteArrayOutputStream;
import org.springframework.stereotype.Service;

@Service
public class PdfReportRenderer {

    private static final Color BRAND = new Color(34, 60, 73);
    private static final Color SOFT = new Color(230, 238, 240);
    private static final Color BORDER = new Color(201, 211, 214);
    private static final Color INK = new Color(20, 35, 43);

    public byte[] render(StandardReportService.Report report) {
        try (ByteArrayOutputStream out = new ByteArrayOutputStream()) {
            Document doc = new Document(PageSize.A4, 40, 40, 40, 48);
            PdfWriter writer = PdfWriter.getInstance(doc, out);
            writer.setPageEvent(new FooterPageEvent());
            doc.addTitle(report.title());
            doc.addAuthor("M-SAFE (SIH 25182)");
            doc.open();

            // Brand header bar
            PdfPTable banner = new PdfPTable(1);
            banner.setWidthPercentage(100);
            PdfPCell bannerCell = new PdfPCell(new Phrase(
                "IRON MINDS  —  M-SAFE (SIH 25182) Safety Report",
                FontFactory.getFont(FontFactory.HELVETICA_BOLD, 14, Color.WHITE)
            ));
            bannerCell.setBackgroundColor(BRAND);
            bannerCell.setPadding(12);
            bannerCell.setBorder(PdfPCell.NO_BORDER);
            banner.addCell(bannerCell);
            doc.add(banner);

            Font titleFont = FontFactory.getFont(FontFactory.HELVETICA_BOLD, 18, INK);
            Paragraph title = new Paragraph(report.title(), titleFont);
            title.setSpacingBefore(14);
            title.setSpacingAfter(6);
            doc.add(title);

            Font metaFont = FontFactory.getFont(FontFactory.HELVETICA, 9.5f, new Color(68, 86, 94));
            doc.add(new Paragraph("Scope: " + report.scope(), metaFont));
            doc.add(new Paragraph("Period: " + report.period_label(), metaFont));
            doc.add(new Paragraph("Generated: " + report.generated_at(), metaFont));
            doc.add(new Paragraph(String.format("Prepared by: %s (%s, ID %s)",
                report.prepared_by().name(), report.prepared_by().role(), report.prepared_by().id()), metaFont));

            Font h2Font = FontFactory.getFont(FontFactory.HELVETICA_BOLD, 11.5f, BRAND);
            Font bodyFont = FontFactory.getFont(FontFactory.HELVETICA, 9.5f, INK);
            Font thFont = FontFactory.getFont(FontFactory.HELVETICA_BOLD, 8.5f, INK);
            Font tdFont = FontFactory.getFont(FontFactory.HELVETICA, 8.5f, INK);

            for (StandardReportService.ReportSection s : report.sections()) {
                Paragraph h = new Paragraph(s.heading(), h2Font);
                h.setSpacingBefore(12);
                h.setSpacingAfter(4);
                doc.add(h);

                if (s.text() != null && !s.text().isBlank()) {
                    Paragraph p = new Paragraph(s.text(), bodyFont);
                    p.setSpacingAfter(4);
                    doc.add(p);
                }

                if (s.table() != null) {
                    int cols = Math.max(1, s.table().columns().size());
                    PdfPTable table = new PdfPTable(cols);
                    table.setWidthPercentage(100);
                    table.setSpacingBefore(3);
                    table.setSpacingAfter(4);

                    for (String col : s.table().columns()) {
                        PdfPCell cell = new PdfPCell(new Phrase(col, thFont));
                        cell.setBackgroundColor(SOFT);
                        cell.setBorderColor(BORDER);
                        cell.setPadding(5);
                        table.addCell(cell);
                    }

                    if (s.table().rows().isEmpty()) {
                        PdfPCell empty = new PdfPCell(new Phrase("No records", tdFont));
                        empty.setColspan(cols);
                        empty.setBorderColor(BORDER);
                        empty.setPadding(5);
                        table.addCell(empty);
                    } else {
                        for (var row : s.table().rows()) {
                            for (int i = 0; i < cols; i++) {
                                String val = i < row.size() && row.get(i) != null ? row.get(i) : "";
                                PdfPCell cell = new PdfPCell(new Phrase(val, tdFont));
                                cell.setBorderColor(BORDER);
                                cell.setPadding(4.5f);
                                table.addCell(cell);
                            }
                        }
                    }
                    doc.add(table);
                }
            }

            Paragraph signTitle = new Paragraph("Sign-off", h2Font);
            signTitle.setSpacingBefore(16);
            signTitle.setSpacingAfter(4);
            doc.add(signTitle);
            doc.add(new Paragraph("Prepared by: " + report.prepared_by().name() + ", " + report.prepared_by().role() + " (ID " + report.prepared_by().id() + ")", bodyFont));
            Paragraph sig = new Paragraph("Reviewed by: ______________________________    Date: ______________", bodyFont);
            sig.setSpacingBefore(10);
            doc.add(sig);

            doc.close();
            return out.toByteArray();
        } catch (Exception ex) {
            throw new IllegalStateException("Failed to render PDF report", ex);
        }
    }

    private static class FooterPageEvent extends PdfPageEventHelper {
        @Override
        public void onEndPage(PdfWriter writer, Document document) {
            Font f = FontFactory.getFont(FontFactory.HELVETICA, 8, new Color(107, 124, 131));
            Phrase footer = new Phrase("M-SAFE (SIH 25182) — Generated from stored compliance records — Page " + writer.getPageNumber(), f);
            com.lowagie.text.pdf.ColumnText.showTextAligned(
                writer.getDirectContent(),
                Element.ALIGN_CENTER,
                footer,
                (document.left() + document.right()) / 2,
                document.bottom() - 18,
                0
            );
        }
    }
}
