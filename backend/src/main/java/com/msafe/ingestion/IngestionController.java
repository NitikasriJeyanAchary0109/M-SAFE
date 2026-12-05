package com.msafe.ingestion;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.msafe.config.MsafeProperties;
import com.msafe.domain.AlertEntity;
import com.msafe.domain.EnvironmentReadingEntity;
import com.msafe.domain.HelmetStatusEntity;
import com.msafe.domain.Role;
import com.msafe.domain.WearableReadingEntity;
import com.msafe.security.MsafePrincipal;
import jakarta.servlet.http.HttpServletRequest;
import java.util.List;
import java.util.Map;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;
import org.springframework.web.server.ResponseStatusException;

@RestController
@RequestMapping("/api")
public class IngestionController {

    public record BatchScanRequest(List<IngestionService.PpeScanRequest> scans) {}
    public record SosTriggerRequest(String worker_id, String zone_id, String client_event_id) {}
    public record SosResolveRequest(String worker_id) {}

    private final IngestionService ingestionService;
    private final MsafeProperties properties;
    private final ObjectMapper objectMapper;

    public IngestionController(IngestionService ingestionService, MsafeProperties properties, ObjectMapper objectMapper) {
        this.ingestionService = ingestionService;
        this.properties = properties;
        this.objectMapper = objectMapper;
    }

    @PostMapping("/entry/ppe-scan")
    public ResponseEntity<IngestionService.PpeScanResult> ppeScan(
        @RequestBody IngestionService.PpeScanRequest req,
        HttpServletRequest httpReq
    ) {
        verifyHardwareKey(httpReq);
        return ResponseEntity.status(HttpStatus.CREATED).body(ingestionService.ingestPpeScan(req, false));
    }

    @PostMapping("/entry/ppe-scan-batch")
    public Map<String, Object> ppeScanBatch(@RequestBody BatchScanRequest req, HttpServletRequest httpReq) {
        verifyHardwareKey(httpReq);
        if (req.scans() == null || req.scans().isEmpty()) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Expected non-empty scans array.");
        }
        List<IngestionService.PpeScanResult> results = ingestionService.ingestPpeScanBatch(req.scans());
        return Map.of(
            "success", true,
            "synced_count", results.size(),
            "results", results
        );
    }

    @PostMapping("/sensors/wearable")
    public ResponseEntity<Map<String, Object>> wearable(
        @RequestBody IngestionService.WearableRequest req,
        HttpServletRequest httpReq
    ) {
        verifyHardwareKey(httpReq);
        if (req.worker_id() == null || req.worker_id().isBlank()) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Missing required field: worker_id");
        }
        WearableReadingEntity saved = ingestionService.ingestWearable(req);
        return ResponseEntity.status(HttpStatus.CREATED).body(Map.of(
            "success", true,
            "id", saved.getId(),
            "worker_id", saved.getWorkerId(),
            "fall_detected", saved.isFallDetected(),
            "sos_triggered", saved.isSosTriggered(),
            "timestamp", saved.getRecordedAt().toString()
        ));
    }

    @PostMapping("/sensors/helmet")
    public ResponseEntity<Map<String, Object>> helmet(
        @RequestBody IngestionService.HelmetRequest req,
        HttpServletRequest httpReq
    ) {
        verifyHardwareKey(httpReq);
        HelmetStatusEntity saved = ingestionService.ingestHelmet(req);
        return ResponseEntity.status(HttpStatus.CREATED).body(Map.of(
            "success", true,
            "id", saved.getId(),
            "worker_id", saved.getWorkerId(),
            "helmet_worn", saved.isHelmetWorn(),
            "timestamp", saved.getRecordedAt().toString()
        ));
    }

    @PostMapping("/sensors/environment")
    public ResponseEntity<Map<String, Object>> environment(
        @RequestBody IngestionService.EnvironmentRequest req,
        HttpServletRequest httpReq
    ) {
        verifyHardwareKey(httpReq);
        EnvironmentReadingEntity saved = ingestionService.ingestEnvironment(req);
        boolean critical = saved.isFlameDetected() || saved.getMq4() > 380 || saved.getMq7() > 180;
        boolean warning = saved.getMq4() > 250 || saved.getMq2() > 400 || saved.getTemperature() > 44;
        String status = critical ? "critical" : (warning ? "warning" : "safe");
        return ResponseEntity.status(HttpStatus.CREATED).body(Map.of(
            "success", true,
            "id", saved.getId(),
            "zone_id", saved.getZoneId(),
            "derived_gas_status", status,
            "timestamp", saved.getRecordedAt().toString()
        ));
    }

    @PostMapping("/lora/packet")
    public ResponseEntity<Map<String, Object>> loraPacket(@RequestBody String rawBody, HttpServletRequest httpReq) {
        verifyHardwareKey(httpReq);
        try {
            int brace = rawBody.indexOf('{');
            String jsonPart = brace >= 0 ? rawBody.substring(brace) : rawBody;
            JsonNode root = objectMapper.readTree(jsonPart);
            String type = root.path("type").asText("").toUpperCase();
            JsonNode payload = root.has("payload") ? root.get("payload") : root;

            if ("HEALTH".equals(type)) {
                var wReq = objectMapper.treeToValue(payload, IngestionService.WearableRequest.class);
                WearableReadingEntity saved = ingestionService.ingestWearable(wReq);
                return ResponseEntity.status(HttpStatus.CREATED).body(Map.of("success", true, "type", "HEALTH", "id", saved.getId()));
            }
            if ("ENV".equals(type)) {
                var eReq = objectMapper.treeToValue(payload, IngestionService.EnvironmentRequest.class);
                EnvironmentReadingEntity saved = ingestionService.ingestEnvironment(eReq);
                return ResponseEntity.status(HttpStatus.CREATED).body(Map.of("success", true, "type", "ENV", "id", saved.getId()));
            }
            return ResponseEntity.ok(Map.of("success", true, "message", "LoRa packet acknowledged", "type", type));
        } catch (Exception ex) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Malformed LoRa packet: " + ex.getMessage());
        }
    }

    @PostMapping("/sos/trigger")
    public ResponseEntity<Map<String, Object>> triggerSos(
        @RequestBody(required = false) SosTriggerRequest req,
        @AuthenticationPrincipal MsafePrincipal principal
    ) {
        String targetWorker = (req != null && req.worker_id() != null && !req.worker_id().isBlank())
            ? req.worker_id()
            : principal.id();
        if (principal.role() == Role.MINE_WORKER && !principal.id().equalsIgnoreCase(targetWorker)) {
            throw new ResponseStatusException(HttpStatus.FORBIDDEN, "Workers can only trigger their own SOS.");
        }
        AlertEntity alert = ingestionService.triggerSos(
            targetWorker,
            req != null ? req.zone_id() : null,
            req != null ? req.client_event_id() : null
        );
        return ResponseEntity.status(HttpStatus.CREATED).body(Map.of("success", true, "alert", alert));
    }

    @PostMapping("/sos/resolve")
    public Map<String, Object> resolveSos(
        @RequestBody(required = false) SosResolveRequest req,
        @AuthenticationPrincipal MsafePrincipal principal
    ) {
        if (!principal.isStaff()) {
            throw new ResponseStatusException(HttpStatus.FORBIDDEN, "Only supervisors can resolve SOS alerts.");
        }
        int resolved = ingestionService.resolveCriticalAlerts(principal.name(), req != null ? req.worker_id() : null);
        return Map.of("success", true, "resolved_count", resolved);
    }

    private void verifyHardwareKey(HttpServletRequest req) {
        if (properties.hardware() == null || !properties.hardware().requireKey()) return;
        String key = req.getHeader("X-Hardware-Key");
        if (key == null || !key.equals(properties.hardware().apiKey())) {
            throw new ResponseStatusException(HttpStatus.UNAUTHORIZED, "Invalid hardware API key.");
        }
    }
}
