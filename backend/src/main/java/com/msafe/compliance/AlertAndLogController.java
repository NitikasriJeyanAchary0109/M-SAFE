package com.msafe.compliance;

import com.msafe.domain.AlertEntity;
import com.msafe.domain.AttendanceRecordEntity;
import com.msafe.domain.EnvironmentReadingEntity;
import com.msafe.domain.PpeEntryLogEntity;
import com.msafe.domain.Role;
import com.msafe.domain.WorkerEntity;
import com.msafe.domain.repo.AlertRepository;
import com.msafe.domain.repo.AttendanceRecordRepository;
import com.msafe.domain.repo.EnvironmentReadingRepository;
import com.msafe.domain.repo.HelmetStatusRepository;
import com.msafe.domain.repo.PpeEntryLogRepository;
import com.msafe.domain.repo.WearableReadingRepository;
import com.msafe.domain.repo.WorkerRepository;
import com.msafe.ingestion.AlertEvaluationService;
import com.msafe.security.MsafePrincipal;
import java.time.Instant;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import java.util.stream.Collectors;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.PageRequest;
import org.springframework.http.HttpStatus;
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
public class AlertAndLogController {

    public record ResolveAlertRequest(String resolution_note, String client_event_id) {}

    private static final List<String> ZONES = List.of("zone-a", "zone-b", "zone-c", "zone-d");

    private final AlertRepository alertRepository;
    private final PpeEntryLogRepository ppeEntryLogRepository;
    private final AttendanceRecordRepository attendanceRepository;
    private final WorkerRepository workerRepository;
    private final WearableReadingRepository wearableRepository;
    private final HelmetStatusRepository helmetRepository;
    private final EnvironmentReadingRepository environmentRepository;
    private final AlertEvaluationService alertEvaluationService;

    public AlertAndLogController(
        AlertRepository alertRepository,
        PpeEntryLogRepository ppeEntryLogRepository,
        AttendanceRecordRepository attendanceRepository,
        WorkerRepository workerRepository,
        WearableReadingRepository wearableRepository,
        HelmetStatusRepository helmetRepository,
        EnvironmentReadingRepository environmentRepository,
        AlertEvaluationService alertEvaluationService
    ) {
        this.alertRepository = alertRepository;
        this.ppeEntryLogRepository = ppeEntryLogRepository;
        this.attendanceRepository = attendanceRepository;
        this.workerRepository = workerRepository;
        this.wearableRepository = wearableRepository;
        this.helmetRepository = helmetRepository;
        this.environmentRepository = environmentRepository;
        this.alertEvaluationService = alertEvaluationService;
    }

    @GetMapping("/alerts")
    public Map<String, Object> listAlerts(
        @RequestParam(defaultValue = "0") int page,
        @RequestParam(defaultValue = "25") int size,
        @RequestParam(required = false) Boolean resolved,
        @AuthenticationPrincipal MsafePrincipal principal
    ) {
        int clampedSize = Math.min(Math.max(size, 1), 100);
        Page<AlertEntity> all = alertRepository.findAllByOrderByCreatedAtDesc(PageRequest.of(page, clampedSize));
        Set<String> visibleWorkers = visibleWorkerIds(principal);

        List<AlertEntity> filtered = all.getContent().stream()
            .filter(a -> resolved == null || a.isResolved() == resolved)
            .filter(a -> canSeeAlert(principal, visibleWorkers, a))
            .toList();

        return Map.of(
            "count", filtered.size(),
            "total_elements", all.getTotalElements(),
            "alerts", filtered
        );
    }

    @PostMapping("/alerts/{id}/resolve")
    public Map<String, Object> resolveAlert(
        @PathVariable UUID id,
        @RequestBody(required = false) ResolveAlertRequest req,
        @AuthenticationPrincipal MsafePrincipal principal
    ) {
        if (!principal.isStaff()) {
            throw new ResponseStatusException(HttpStatus.FORBIDDEN, "Only supervisors can resolve alerts.");
        }
        AlertEntity alert = alertRepository.findById(id)
            .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Alert not found."));

        if (!alert.isResolved()) {
            alert.setResolved(true);
            alert.setResolvedBy(principal.name() + " (" + principal.id() + ")");
            alert.setResolvedAt(Instant.now());
            alert.setResolutionNote(req != null && req.resolution_note() != null ? req.resolution_note() : "Acknowledged & resolved");
            alert = alertRepository.save(alert);
            alertEvaluationService.broadcastAlert(alert);
        }
        return Map.of("success", true, "alert", alert);
    }

    @GetMapping("/compliance/logs")
    public Map<String, Object> complianceLogs(
        @RequestParam(required = false) String worker_id,
        @RequestParam(required = false) Boolean compliant,
        @RequestParam(defaultValue = "0") int page,
        @RequestParam(defaultValue = "25") int size,
        @AuthenticationPrincipal MsafePrincipal principal
    ) {
        int clampedSize = Math.min(Math.max(size, 1), 100);
        Set<String> visibleWorkers = visibleWorkerIds(principal);

        String targetWorker = principal.role() == Role.MINE_WORKER ? principal.id() : worker_id;
        Page<PpeEntryLogEntity> pageResult = (targetWorker != null && !targetWorker.isBlank())
            ? ppeEntryLogRepository.findByWorkerIdOrderByScannedAtDesc(targetWorker, PageRequest.of(page, clampedSize))
            : (compliant != null
                ? ppeEntryLogRepository.findByCompliantOrderByScannedAtDesc(compliant, PageRequest.of(page, clampedSize))
                : ppeEntryLogRepository.findAllByOrderByScannedAtDesc(PageRequest.of(page, clampedSize)));

        List<Map<String, Object>> rows = pageResult.getContent().stream()
            .filter(log -> visibleWorkers == null || visibleWorkers.contains(log.getWorkerId()))
            .filter(log -> compliant == null || log.isCompliant() == compliant)
            .map(this::toLogDto)
            .toList();

        return Map.of(
            "count", rows.size(),
            "page", page,
            "total_elements", pageResult.getTotalElements(),
            "logs", rows
        );
    }

    @GetMapping("/attendance")
    public Map<String, Object> attendance(
        @RequestParam(required = false) String worker_id,
        @AuthenticationPrincipal MsafePrincipal principal
    ) {
        Set<String> visibleWorkers = visibleWorkerIds(principal);
        String target = principal.role() == Role.MINE_WORKER ? principal.id() : worker_id;

        List<AttendanceRecordEntity> records = (target != null && !target.isBlank())
            ? attendanceRepository.findByWorkerIdOrderByAttendanceDateDesc(target)
            : attendanceRepository.findAll().stream()
                .filter(r -> visibleWorkers == null || visibleWorkers.contains(r.getWorkerId()))
                .toList();

        return Map.of("count", records.size(), "records", records);
    }

    @GetMapping("/readings/latest")
    public Map<String, Object> latestReadings(@AuthenticationPrincipal MsafePrincipal principal) {
        Set<String> visibleWorkers = visibleWorkerIds(principal);
        List<WorkerEntity> workers = workerRepository.findAll().stream()
            .filter(w -> visibleWorkers == null || visibleWorkers.contains(w.getWorkerId()))
            .toList();

        Map<String, Object> wearables = new LinkedHashMap<>();
        Map<String, Object> helmets = new LinkedHashMap<>();
        Map<String, Object> ppeScans = new LinkedHashMap<>();

        for (WorkerEntity w : workers) {
            wearableRepository.findFirstByWorkerIdOrderByRecordedAtDesc(w.getWorkerId())
                .ifPresent(r -> wearables.put(w.getWorkerId(), Map.of(
                    "worker_id", r.getWorkerId(),
                    "worker_name", r.getWorkerName(),
                    "heart_rate", r.getHeartRate(),
                    "spo2", r.getSpo2(),
                    "mpu6050", Map.of(
                        "accel_x", r.getAccelX(),
                        "accel_y", r.getAccelY(),
                        "accel_z", r.getAccelZ(),
                        "fall_detected", r.isFallDetected()
                    ),
                    "sos_triggered", r.isSosTriggered(),
                    "timestamp", r.getRecordedAt().toString()
                )));
            helmetRepository.findFirstByWorkerIdOrderByRecordedAtDesc(w.getWorkerId())
                .ifPresent(h -> helmets.put(w.getWorkerId(), Map.of(
                    "worker_id", h.getWorkerId(),
                    "helmet_worn", h.isHelmetWorn(),
                    "timestamp", h.getRecordedAt().toString()
                )));
            ppeEntryLogRepository.findFirstByWorkerIdOrderByScannedAtDesc(w.getWorkerId())
                .ifPresent(p -> ppeScans.put(w.getWorkerId(), toLogDto(p)));
        }

        Map<String, EnvironmentReadingEntity> envMap = new LinkedHashMap<>();
        for (String z : ZONES) {
            environmentRepository.findFirstByZoneIdOrderByRecordedAtDesc(z).ifPresent(e -> envMap.put(z, e));
        }

        List<AlertEntity> recentAlerts = alertRepository.findTop50ByOrderByCreatedAtDesc().stream()
            .filter(a -> canSeeAlert(principal, visibleWorkers, a))
            .limit(10)
            .toList();

        return Map.of(
            "database_status", "ONLINE",
            "wearables", wearables,
            "helmets", helmets,
            "ppe_scans", ppeScans,
            "environment", envMap,
            "recent_alerts", recentAlerts
        );
    }

    private Map<String, Object> toLogDto(PpeEntryLogEntity p) {
        Map<String, Object> m = new LinkedHashMap<>();
        m.put("id", p.getId());
        m.put("external_scan_id", p.getExternalScanId());
        m.put("worker_id", p.getWorkerId());
        m.put("worker_name", p.getWorkerName());
        m.put("helmet", p.isHelmet());
        m.put("vest", p.isVest());
        m.put("gloves", p.isGloves());
        m.put("boots", p.isBoots());
        m.put("cap_lamp", p.isCapLamp());
        m.put("gas_detector", p.isGasDetector());
        m.put("self_rescuer", p.isSelfRescuer());
        m.put("compliant", p.isCompliant());
        m.put("access_granted", p.isAccessGranted());
        m.put("missing_items", p.missingItems());
        m.put("face_confidence", p.getFaceConfidence());
        m.put("gate_id", p.getGateId());
        m.put("gps_lat", p.getGpsLat());
        m.put("gps_lng", p.getGpsLng());
        m.put("geo_location", p.getGeoLocation());
        m.put("incident_reason", p.getIncidentReason());
        m.put("offline_synced", p.isOfflineSynced());
        m.put("timestamp", p.getScannedAt().toString());
        return m;
    }

    private Set<String> visibleWorkerIds(MsafePrincipal principal) {
        if (principal.role() == Role.MINE_WORKER) {
            return Set.of(principal.id());
        }
        if (principal.role() == Role.SHIFT_INCHARGE && principal.shift() != null) {
            String myShift = shiftCode(principal.shift());
            return workerRepository.findAll().stream()
                .filter(w -> shiftCode(w.getShift()).equals(myShift))
                .map(WorkerEntity::getWorkerId)
                .collect(Collectors.toSet());
        }
        return null; // Safety Officer & Mine Manager see all
    }

    private static boolean canSeeAlert(MsafePrincipal principal, Set<String> visibleWorkers, AlertEntity a) {
        if (principal.role() == Role.MINE_WORKER) {
            return principal.id().equalsIgnoreCase(a.getWorkerId());
        }
        if (principal.role() == Role.SHIFT_INCHARGE && visibleWorkers != null) {
            return a.getWorkerId() == null || visibleWorkers.contains(a.getWorkerId());
        }
        return true;
    }

    private static String shiftCode(String s) {
        if (s == null) return "";
        String lower = s.toLowerCase();
        if (lower.contains("shift a")) return "shift a";
        if (lower.contains("shift b")) return "shift b";
        if (lower.contains("shift c")) return "shift c";
        return lower;
    }
}
