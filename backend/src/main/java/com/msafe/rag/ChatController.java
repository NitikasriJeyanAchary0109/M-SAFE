package com.msafe.rag;

import com.msafe.domain.WorkerEntity;
import com.msafe.domain.repo.WorkerRepository;
import com.msafe.reporting.PdfReportRenderer;
import com.msafe.reporting.StandardReportService;
import com.msafe.security.MsafePrincipal;
import java.util.ArrayList;
import java.util.HashSet;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Set;
import java.util.regex.Matcher;
import java.util.regex.Pattern;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.http.ContentDisposition;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;
import org.springframework.web.server.ResponseStatusException;

@RestController
@RequestMapping("/api")
public class ChatController {

    private static final Logger log = LoggerFactory.getLogger(ChatController.class);
    private static final String NOT_FOUND =
        "I could not find that in the M-SAFE records. I can only answer from the M-SAFE knowledge base and stored records you are allowed to see. Please ask your Shift In Charge or Safety Officer.";

    public record ChatRequest(String message, List<Map<String, String>> history) {}
    public record ChatSource(String ref, String title, String source) {}
    public record ReportCard(String id, String title, String type, String period_label, String scope) {}
    public record ChatReply(String answer, String mode, String notice, List<ChatSource> sources, ReportCard report) {}

    private final KnowledgeBaseService kb;
    private final StandardReportService reportService;
    private final PdfReportRenderer pdfRenderer;
    private final GeminiClient geminiClient;
    private final WorkerRepository workerRepository;

    public ChatController(
        KnowledgeBaseService kb,
        StandardReportService reportService,
        PdfReportRenderer pdfRenderer,
        GeminiClient geminiClient,
        WorkerRepository workerRepository
    ) {
        this.kb = kb;
        this.reportService = reportService;
        this.pdfRenderer = pdfRenderer;
        this.geminiClient = geminiClient;
        this.workerRepository = workerRepository;
    }

    @PostMapping("/chat")
    public ChatReply chat(@RequestBody ChatRequest req, @AuthenticationPrincipal MsafePrincipal viewer) {
        if (!viewer.isStaff()) {
            throw new ResponseStatusException(HttpStatus.FORBIDDEN, "Chatbot is available only to Shift In-Charge, Safety Officer, and Mine Manager roles.");
        }
        String text = req.message() != null ? req.message().trim() : "";
        if (text.isEmpty()) throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "message is required");
        if (text.length() > 1000) throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "message is too long (max 1000 characters)");

        if (!geminiClient.isConfigured()) {
            return offlineReply(viewer, text, "No GEMINI_API_KEY is set on the server, so answers are quoted directly from the records.");
        }

        KnowledgeBaseService.Retrieval retrieval = kb.retrieve(viewer, text, 8);
        List<ChatSource> sources = new ArrayList<>();
        StringBuilder ctx = new StringBuilder();
        for (int i = 0; i < retrieval.hits().size(); i++) {
            Bm25Index.KnowledgeDoc d = retrieval.hits().get(i).doc();
            String ref = "S" + (i + 1);
            sources.add(new ChatSource(ref, d.title(), d.source()));
            ctx.append("[").append(ref).append("] ").append(d.title()).append(" (").append(d.source()).append(")\n")
               .append(d.text()).append("\n\n");
        }
        String contextBlock = ctx.isEmpty() ? "(no matching passages)" : ctx.toString();

        try {
            GeminiClient.GeminiResult res = geminiClient.chat(viewer, text, contextBlock, req.history());
            String answer = (res.answer() == null || res.answer().isBlank()) ? NOT_FOUND : res.answer();
            List<ChatSource> used = sources.stream().filter(s -> answer.contains("[" + s.ref() + "]")).toList();
            return new ChatReply(answer, "llm", null, used, toCard(res.report()));
        } catch (Exception ex) {
            log.warn("Gemini call failed, falling back to BM25 retrieval: {}", ex.getMessage());
            return offlineReply(viewer, text, "Google Gemini is unavailable right now, so this answer is quoted directly from the records.");
        }
    }

    @GetMapping("/chat/reports/{id}/pdf")
    public ResponseEntity<byte[]> downloadChatPdf(@PathVariable String id, @AuthenticationPrincipal MsafePrincipal viewer) {
        if (!viewer.isStaff()) {
            throw new ResponseStatusException(HttpStatus.FORBIDDEN, "Chatbot reports are restricted to supervisory roles.");
        }
        StandardReportService.Report report = reportService.getForViewer(id, viewer);
        if (report == null) {
            throw new ResponseStatusException(HttpStatus.NOT_FOUND, "Report not found or not yours. Generate it again.");
        }
        return pdfResponse(report);
    }

    @GetMapping("/reports/pdf")
    public ResponseEntity<byte[]> generateAndDownloadPdf(
        @RequestParam(required = false) String type,
        @RequestParam(defaultValue = "weekly") String period,
        @RequestParam(required = false) String worker_id,
        @RequestParam(required = false) String shift,
        @AuthenticationPrincipal MsafePrincipal viewer
    ) {
        try {
            StandardReportService.Report report = reportService.buildAndSave(viewer, type, period, worker_id, shift);
            return pdfResponse(report);
        } catch (StandardReportService.ReportException ex) {
            throw new ResponseStatusException(HttpStatus.FORBIDDEN, ex.getMessage());
        }
    }

    @GetMapping("/chat/status")
    public Map<String, Object> status(@AuthenticationPrincipal MsafePrincipal viewer) {
        if (viewer == null || !viewer.isStaff()) {
            throw new ResponseStatusException(HttpStatus.FORBIDDEN, "Chatbot is restricted to supervisory roles.");
        }
        return Map.of(
            "mode", geminiClient.isConfigured() ? "llm" : "retrieval",
            "provider", "google_gemini",
            "model", geminiClient.isConfigured() ? geminiClient.modelName() : "",
            "report_types", StandardReportService.REPORT_TITLES,
            "workers", workerRepository.count()
        );
    }

    private ResponseEntity<byte[]> pdfResponse(StandardReportService.Report report) {
        byte[] pdf = pdfRenderer.render(report);
        HttpHeaders headers = new HttpHeaders();
        headers.setContentType(MediaType.APPLICATION_PDF);
        headers.setContentDisposition(ContentDisposition.attachment()
            .filename("M-SAFE_" + report.type() + "_" + report.period() + ".pdf")
            .build());
        return new ResponseEntity<>(pdf, headers, HttpStatus.OK);
    }

    private ChatReply offlineReply(MsafePrincipal viewer, String message, String notice) {
        if (Pattern.compile("\\b(report|generate|prepare|submit|export|pdf|register)\\b", Pattern.CASE_INSENSITIVE).matcher(message).find()) {
            String type = detectReportType(message, viewer);
            String period = detectPeriod(message);
            Matcher idM = Pattern.compile("\\b(W\\d{3}|WM-\\d{4})\\b", Pattern.CASE_INSENSITIVE).matcher(message);
            String workerId = idM.find() ? idM.group(1) : null;
            if (workerId == null) {
                String lower = message.toLowerCase(Locale.ROOT);
                workerId = kb.visibleWorkers(viewer).stream()
                    .filter(w -> w.getName().length() > 2 && lower.contains(w.getName().toLowerCase(Locale.ROOT).split(" ")[0]))
                    .map(WorkerEntity::getWorkerId)
                    .findFirst()
                    .orElse(null);
            }

            try {
                StandardReportService.Report report = reportService.buildAndSave(viewer, type, period, workerId, null);
                String answer = String.format("I generated the %s (%s, %s). It has %d sections and is ready to download as a PDF.",
                    report.title(), report.scope(), report.period_label(), report.sections().size());
                return new ChatReply(answer, "retrieval", notice, List.of(), toCard(report));
            } catch (StandardReportService.ReportException ex) {
                return new ChatReply(ex.getMessage(), "retrieval", notice, List.of(), null);
            }
        }

        KnowledgeBaseService.Retrieval retrieval = kb.retrieve(viewer, message, 4);
        if (retrieval.hits().isEmpty() || retrieval.topScore() < 1.2) {
            return new ChatReply(NOT_FOUND, "retrieval", notice, List.of(), null);
        }

        Set<String> qTokens = new HashSet<>(Bm25Index.tokenize(message));
        List<ChatSource> sources = new ArrayList<>();
        List<String> snippets = new ArrayList<>();
        for (int i = 0; i < retrieval.hits().size(); i++) {
            Bm25Index.KnowledgeDoc d = retrieval.hits().get(i).doc();
            String ref = "S" + (i + 1);
            sources.add(new ChatSource(ref, d.title(), d.source()));
            snippets.add(bestParagraph(d.text(), qTokens) + " [" + ref + "]");
        }
        return new ChatReply("From the M-SAFE records:\n\n" + String.join("\n\n", snippets), "retrieval", notice, sources, null);
    }

    private static String bestParagraph(String text, Set<String> qTokens) {
        String[] paras = text.split("\\R\\s*\\R");
        String best = paras[0];
        long bestScore = -1;
        for (String p : paras) {
            long overlap = Bm25Index.tokenize(p).stream().filter(qTokens::contains).count();
            if (overlap > bestScore) {
                bestScore = overlap;
                best = p;
            }
        }
        return best;
    }

    private static String detectPeriod(String msg) {
        if (Pattern.compile("\\b(today|daily|24 ?h|last day)\\b", Pattern.CASE_INSENSITIVE).matcher(msg).find()) return "daily";
        if (Pattern.compile("\\b(week|weekly|7 days)\\b", Pattern.CASE_INSENSITIVE).matcher(msg).find()) return "weekly";
        if (Pattern.compile("\\b(month|monthly|30 days)\\b", Pattern.CASE_INSENSITIVE).matcher(msg).find()) return "monthly";
        return "all";
    }

    private static String detectReportType(String msg, MsafePrincipal viewer) {
        if (Pattern.compile("\\b(statutory|dgms|form iv|register|ppe compliance)\\b", Pattern.CASE_INSENSITIVE).matcher(msg).find())
            return "ppe_compliance_statutory";
        if (Pattern.compile("\\b(mine operations|operations summary|mine summary|overall|whole mine|entire mine)\\b", Pattern.CASE_INSENSITIVE).matcher(msg).find())
            return "mine_operations_summary";
        if (Pattern.compile("\\bshift\\b", Pattern.CASE_INSENSITIVE).matcher(msg).find())
            return "shift_safety_report";
        if (Pattern.compile("\\b(individual|worker|my|me|W\\d{3}|WM-\\d{4})\\b", Pattern.CASE_INSENSITIVE).matcher(msg).find())
            return "individual_compliance";
        return StandardReportService.DEFAULT_REPORT.get(viewer.role());
    }

    private static ReportCard toCard(StandardReportService.Report r) {
        return r == null ? null : new ReportCard(r.id(), r.title(), r.type(), r.period_label(), r.scope());
    }
}
