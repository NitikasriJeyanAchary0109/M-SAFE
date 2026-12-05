package com.msafe.rag;

import com.fasterxml.jackson.databind.JsonNode;
import com.msafe.config.MsafeProperties;
import com.msafe.reporting.StandardReportService;
import com.msafe.security.MsafePrincipal;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import org.springframework.http.MediaType;
import org.springframework.stereotype.Service;
import org.springframework.web.client.RestClient;

@Service
public class GeminiClient {

    public record GeminiResult(String answer, StandardReportService.Report report) {}

    private static final String SYSTEM_PROMPT = """
        You are the M-SAFE (SIH 25182) assistant for an underground coal mine.
        Answer ONLY from the CONTEXT passages supplied with the user's question. They hold enterprise SOPs and live database records. Do not use outside knowledge and never guess numbers, dates, names, or rules. If the context does not contain the answer, say you could not find it in the M-SAFE records and suggest asking the Shift In Charge or Safety Officer.
        Cite passages inline as [S1], [S2] after the sentence they support.
        When the user asks to generate, prepare, create, submit, or export a report, call the generate_report tool instead of writing the report yourself. After the tool returns, summarize the key figures in 2-3 sentences and tell the user the PDF is ready to download.
        Keep answers concise and plain. Respect the signed-in role's data scope.""";

    private final MsafeProperties properties;
    private final StandardReportService reportService;
    private final RestClient restClient;

    public GeminiClient(MsafeProperties properties, StandardReportService reportService) {
        this.properties = properties;
        this.reportService = reportService;
        this.restClient = RestClient.create();
    }

    public boolean isConfigured() {
        return properties.rag() != null
            && properties.rag().geminiApiKey() != null
            && !properties.rag().geminiApiKey().isBlank();
    }

    public String modelName() {
        return (properties.rag() != null && properties.rag().geminiModel() != null && !properties.rag().geminiModel().isBlank())
            ? properties.rag().geminiModel()
            : "gemini-2.5-flash";
    }

    public GeminiResult chat(
        MsafePrincipal viewer,
        String userMessage,
        String contextBlock,
        List<Map<String, String>> history
    ) {
        String apiKey = properties.rag().geminiApiKey().trim();
        String url = "https://generativelanguage.googleapis.com/v1beta/models/" + modelName() + ":generateContent?key=" + apiKey;

        List<Map<String, Object>> contents = new ArrayList<>();
        if (history != null) {
            int start = Math.max(0, history.size() - 6);
            for (int i = start; i < history.size(); i++) {
                Map<String, String> turn = history.get(i);
                String text = turn.get("text");
                String from = turn.get("from");
                if (text == null || text.isBlank()) continue;
                String role = "me".equals(from) ? "user" : "model";
                if (contents.isEmpty() && !"user".equals(role)) continue;
                contents.add(Map.of("role", role, "parts", List.of(Map.of("text", text))));
            }
        }

        String prompt = String.format(
            "Signed-in user: %s, %s, ID %s, shift %s.\n\nCONTEXT:\n%s\n\nQUESTION: %s",
            viewer.name(), viewer.role().code(), viewer.id(), viewer.shift() != null ? viewer.shift() : "n/a",
            contextBlock, userMessage
        );
        contents.add(Map.of("role", "user", "parts", List.of(Map.of("text", prompt))));

        List<Map<String, Object>> tools = List.of(Map.of(
            "functionDeclarations", List.of(Map.of(
                "name", "generate_report",
                "description", "Generate a standard M-SAFE report from stored records and prepare it as a downloadable PDF.",
                "parameters", Map.of(
                    "type", "OBJECT",
                    "properties", Map.of(
                        "report_type", Map.of("type", "STRING", "enum", StandardReportService.REPORT_TYPES),
                        "period", Map.of("type", "STRING", "enum", StandardReportService.PERIODS),
                        "worker_id", Map.of("type", "STRING", "description", "Worker ID e.g. W001 for individual_compliance"),
                        "shift", Map.of("type", "STRING", "description", "Shift name e.g. Shift A")
                    ),
                    "required", List.of("report_type", "period")
                )
            ))
        ));

        StandardReportService.Report generatedReport = null;

        for (int round = 0; round < 3; round++) {
            Map<String, Object> body = new LinkedHashMap<>();
            body.put("systemInstruction", Map.of("parts", List.of(Map.of("text", SYSTEM_PROMPT))));
            body.put("contents", contents);
            body.put("tools", tools);
            body.put("generationConfig", Map.of("temperature", 0.2, "maxOutputTokens", 1024));

            JsonNode res = restClient.post()
                .uri(url)
                .contentType(MediaType.APPLICATION_JSON)
                .body(body)
                .retrieve()
                .body(JsonNode.class);

            JsonNode candidateContent = res != null ? res.path("candidates").path(0).path("content") : null;
            if (candidateContent == null || candidateContent.isMissingNode()) {
                throw new IllegalStateException("Empty Gemini response");
            }

            JsonNode parts = candidateContent.path("parts");
            List<Map<String, Object>> fnCalls = new ArrayList<>();
            StringBuilder textOut = new StringBuilder();
            List<Map<String, Object>> modelParts = new ArrayList<>();

            for (JsonNode part : parts) {
                if (part.has("functionCall")) {
                    JsonNode fc = part.get("functionCall");
                    modelParts.add(Map.of("functionCall", fc));
                    fnCalls.add(Map.of("name", fc.path("name").asText(), "args", fc.path("args")));
                } else if (part.has("text")) {
                    String t = part.get("text").asText();
                    textOut.append(t);
                    modelParts.add(Map.of("text", t));
                }
            }

            if (fnCalls.isEmpty()) {
                return new GeminiResult(textOut.toString().trim(), generatedReport);
            }

            contents.add(Map.of("role", "model", "parts", modelParts));
            List<Map<String, Object>> fnResponseParts = new ArrayList<>();
            for (Map<String, Object> call : fnCalls) {
                String fnName = (String) call.get("name");
                JsonNode args = (JsonNode) call.get("args");
                Map<String, Object> resultPayload;
                try {
                    if (!"generate_report".equals(fnName)) {
                        throw new StandardReportService.ReportException("Unknown tool: " + fnName);
                    }
                    String reportType = args.path("report_type").asText("");
                    String period = args.path("period").asText("all");
                    String workerId = args.has("worker_id") ? args.get("worker_id").asText(null) : null;
                    String shift = args.has("shift") ? args.get("shift").asText(null) : null;

                    generatedReport = reportService.buildAndSave(viewer, reportType, period, workerId, shift);
                    resultPayload = Map.of("ok", true, "summary", reportService.toCompactText(generatedReport));
                } catch (StandardReportService.ReportException ex) {
                    resultPayload = Map.of("ok", false, "error", ex.getMessage());
                }
                fnResponseParts.add(Map.of("functionResponse", Map.of("name", fnName, "response", resultPayload)));
            }
            contents.add(Map.of("role", "user", "parts", fnResponseParts));
        }

        throw new IllegalStateException("Gemini tool loop exceeded max rounds");
    }
}
