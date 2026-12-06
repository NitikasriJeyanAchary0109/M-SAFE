package com.msafe.compliance;

import com.msafe.domain.AlertEntity;
import com.msafe.domain.EnvironmentReadingEntity;
import com.msafe.domain.HelmetStatusEntity;
import com.msafe.domain.PpeEntryLogEntity;
import com.msafe.domain.Role;
import com.msafe.domain.SupervisorNotificationEntity;
import com.msafe.domain.WearableReadingEntity;
import com.msafe.domain.WorkerEntity;
import com.msafe.domain.repo.AlertRepository;
import com.msafe.domain.repo.EnvironmentReadingRepository;
import com.msafe.domain.repo.HelmetStatusRepository;
import com.msafe.domain.repo.PpeEntryLogRepository;
import com.msafe.domain.repo.SupervisorNotificationRepository;
import com.msafe.domain.repo.WearableReadingRepository;
import com.msafe.domain.repo.WorkerRepository;
import com.msafe.notifications.NotificationService;
import com.msafe.security.MsafePrincipal;
import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneOffset;
import java.time.format.DateTimeFormatter;
import java.time.temporal.ChronoUnit;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Set;
import java.util.function.Predicate;
import java.util.stream.Collectors;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.messaging.simp.SimpMessagingTemplate;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;
import org.springframework.web.server.ResponseStatusException;

@RestController
@RequestMapping("/api")
public class AnalyticsAndReportsController {

    public record NotifyRequest(
        String client_event_id,
        String worker_id,
        String type,
        String title,
        String message
    ) {}

    private static final List<String> ZONES = List.of("zone-a", "zone-b", "zone-c", "zone-d");

    private final PredictiveAnalyticsService analyticsService;
    private final WorkerRepository workerRepository;
    private final PpeEntryLogRepository ppeRepository;
    private final AlertRepository alertRepository;
    private final EnvironmentReadingRepository environmentRepository;
    private final WearableReadingRepository wearableRepository;
    private final HelmetStatusRepository helmetRepository;
    private final SupervisorNotificationRepository notificationRepository;
    private final NotificationService notificationService;
    private final SimpMessagingTemplate messagingTemplate;

    public AnalyticsAndReportsController(
        PredictiveAnalyticsService analyticsService,
        WorkerRepository workerRepository,
        PpeEntryLogRepository ppeRepository,
        AlertRepository alertRepository,
        EnvironmentReadingRepository environmentRepository,
        WearableReadingRepository wearableRepository,
        HelmetStatusRepository helmetRepository,
        SupervisorNotificationRepository notificationRepository,
        NotificationService notificationService,
        SimpMessagingTemplate messagingTemplate
    ) {
        this.analyticsService = analyticsService;
        this.workerRepository = workerRepository;
        this.ppeRepository = ppeRepository;
        this.alertRepository = alertRepository;
        this.environmentRepository = environmentRepository;
        this.wearableRepository = wearableRepository;
        this.helmetRepository = helmetRepository;
        this.notificationRepository = notificationRepository;
        this.notificationService = notificationService;
        this.messagingTemplate = messagingTemplate;
    }

    @GetMapping("/compliance/analytics")
    public Map<String, Object> analytics(@AuthenticationPrincipal MsafePrincipal principal) {
        return analyticsService.computeAnalytics(principal);
    }

    @PostMapping("/compliance/notify")
    public ResponseEntity<Map<String, Object>> notifyWorker(
        @RequestBody NotifyRequest req,
        @AuthenticationPrincipal MsafePrincipal principal
    ) {
        if (!principal.isStaff()) {
            throw new ResponseStatusException(HttpStatus.FORBIDDEN, "Only supervisors can send commendations or advisory warnings.");
        }
        if (req.worker_id() == null || req.worker_id().isBlank() || req.type() == null || req.type().isBlank()) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "worker_id and type are required.");
        }

        if (req.client_event_id() != null && !req.client_event_id().isBlank()) {
            var existing = notificationRepository.findByClientEventId(req.client_event_id());
            if (existing.isPresent()) {
                return ResponseEntity.ok(Map.of("success", true, "duplicate", true, "notification", existing.get()));
            }
        }

        WorkerEntity worker = workerRepository.findByWorkerIdIgnoreCase(req.worker_id().trim())
            .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Worker " + req.worker_id() + " not found."));

        String type = req.type().trim().toUpperCase();
        if (!"COMMENDATION".equals(type) && !"ADVISORY_WARNING".equals(type)) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "type must be COMMENDATION or ADVISORY_WARNING.");
        }

        SupervisorNotificationEntity notice = new SupervisorNotificationEntity();
        notice.setClientEventId(req.client_event_id());
        notice.setWorkerId(worker.getWorkerId());
        notice.setWorkerName(worker.getName());
        notice.setType(type);
        notice.setTitle(req.title() != null && !req.title().isBlank()
            ? req.title().trim()
            : ("COMMENDATION".equals(type) ? "Safety Champion Commendation" : "PPE Non-Compliance Advisory Warning"));
        notice.setMessage(req.message() != null && !req.message().isBlank()
            ? req.message().trim()
            : ("COMMENDATION".equals(type)
                ? "Exemplary PPE compliance record acknowledged by " + principal.name() + "."
                : "Mandatory DGMS safety reminder: verify helmet, boots, vest, and gas detector before entry."));
        notice.setIssuedBy(principal.name() + " (" + principal.id() + ")");
        notice.setStatus("DELIVERED");

        SupervisorNotificationEntity saved = notificationRepository.save(notice);
        messagingTemplate.convertAndSend("/topic/workers/" + worker.getWorkerId(), saved);
        notificationService.dispatchSupervisorNotice(saved, null);

        return ResponseEntity.status(HttpStatus.CREATED).body(Map.of(
            "success", true,
            "message", ("COMMENDATION".equals(type) ? "Commendation awarded to " : "Advisory warning issued to ") + worker.getName(),
            "notification", saved
        ));
    }

    @GetMapping("/notifications/me")
    public Map<String, Object> myNotifications(@AuthenticationPrincipal MsafePrincipal principal) {
        List<SupervisorNotificationEntity> list = principal.role() == Role.MINE_WORKER
            ? notificationRepository.findByWorkerIdOrderByCreatedAtDesc(principal.id())
            : notificationRepository.findTop20ByOrderByCreatedAtDesc();
        return Map.of("count", list.size(), "notifications", list);
    }

    @GetMapping("/reports/summary")
    public Map<String, Object> summary(
        @RequestParam(required = false) String zone,
        @RequestParam(required = false) String shift,
        @RequestParam(required = false) String period,
        @AuthenticationPrincipal MsafePrincipal principal
    ) {
        Instant cutoff = switch (period == null ? "all" : period.toLowerCase()) {
            case "daily" -> Instant.now().minus(1, ChronoUnit.DAYS);
            case "weekly" -> Instant.now().minus(7, ChronoUnit.DAYS);
            case "monthly" -> Instant.now().minus(30, ChronoUnit.DAYS);
            default -> Instant.EPOCH;
        };

        List<WorkerEntity> visibleWorkers = visibleWorkers(principal).stream()
            .filter(w -> zone == null || zone.isBlank() || "all".equalsIgnoreCase(zone) || zone.equalsIgnoreCase(w.getAssignedZone()))
            .filter(w -> shift == null || shift.isBlank() || "all".equalsIgnoreCase(shift) || w.getShift().toLowerCase().contains(shift.toLowerCase()))
            .toList();

        Set<String> visibleIds = visibleWorkers.stream().map(WorkerEntity::getWorkerId).collect(Collectors.toSet());

        List<PpeEntryLogEntity> ppeLogs = ppeRepository.findByScannedAtAfterOrderByScannedAtDesc(cutoff).stream()
            .filter(p -> visibleIds.contains(p.getWorkerId()))
            .toList();

        long totalScans = ppeLogs.size();
        long compliantScans = ppeLogs.stream().filter(PpeEntryLogEntity::isCompliant).count();
        long rate = totalScans > 0 ? Math.round((compliantScans * 100.0) / totalScans) : 100;

        List<AlertEntity> alerts = alertRepository.findByCreatedAtAfterOrderByCreatedAtDesc(cutoff).stream()
            .filter(a -> principal.role() != Role.MINE_WORKER || principal.id().equalsIgnoreCase(a.getWorkerId()))
            .filter(a -> principal.role() != Role.SHIFT_INCHARGE || a.getWorkerId() == null || visibleIds.contains(a.getWorkerId()))
            .toList();

        List<EnvironmentReadingEntity> envList = environmentRepository.findByRecordedAtAfterOrderByRecordedAtDesc(cutoff);
        double peakMq4 = envList.stream().mapToDouble(EnvironmentReadingEntity::getMq4).max().orElse(0);
        double peakMq2 = envList.stream().mapToDouble(EnvironmentReadingEntity::getMq2).max().orElse(0);
        double peakMq7 = envList.stream().mapToDouble(EnvironmentReadingEntity::getMq7).max().orElse(0);
        double peakTemp = envList.stream().mapToDouble(EnvironmentReadingEntity::getTemperature).max().orElse(0);

        List<Map<String, Object>> zoneBreakdown = ZONES.stream().map(z -> {
            Map<String, Object> zm = new LinkedHashMap<>();
            zm.put("zone_id", z);
            zm.put("worker_count", visibleWorkers.stream().filter(w -> z.equalsIgnoreCase(w.getAssignedZone())).count());
            zm.put("latest_environment", environmentRepository.findFirstByZoneIdOrderByRecordedAtDesc(z).orElse(null));
            return zm;
        }).toList();

        List<Map<String, Object>> rosterAudit = visibleWorkers.stream().map(w -> {
            WearableReadingEntity lw = wearableRepository.findFirstByWorkerIdOrderByRecordedAtDesc(w.getWorkerId()).orElse(null);
            PpeEntryLogEntity lp = ppeRepository.findFirstByWorkerIdOrderByScannedAtDesc(w.getWorkerId()).orElse(null);
            HelmetStatusEntity lh = helmetRepository.findFirstByWorkerIdOrderByRecordedAtDesc(w.getWorkerId()).orElse(null);

            Map<String, Object> wm = new LinkedHashMap<>();
            wm.put("worker_id", w.getWorkerId());
            wm.put("name", w.getName());
            wm.put("rfid_tag", w.getRfidTag());
            wm.put("shift", w.getShift());
            wm.put("assigned_zone", w.getAssignedZone());
            wm.put("status", w.getStatus());
            wm.put("heart_rate", lw != null ? lw.getHeartRate() : 78);
            wm.put("spo2", lw != null ? lw.getSpo2() : 98);
            wm.put("fall_detected", lw != null && lw.isFallDetected());
            wm.put("sos_triggered", lw != null && lw.isSosTriggered());
            wm.put("ppe_compliant", lp == null || lp.isCompliant());
            wm.put("helmet_worn", lh == null || lh.isHelmetWorn());
            return wm;
        }).toList();

        Map<String, Object> metrics = new LinkedHashMap<>();
        metrics.put("total_registered_workers", visibleWorkers.size());
        metrics.put("active_workers_on_duty", visibleWorkers.stream().filter(w -> "active".equalsIgnoreCase(w.getStatus())).count());
        metrics.put("ppe_compliance_rate", rate);
        metrics.put("total_ppe_scans", totalScans);
        metrics.put("compliant_scans", compliantScans);
        metrics.put("non_compliant_scans", totalScans - compliantScans);
        metrics.put("critical_incidents_count", alerts.stream().filter(a -> "critical".equals(a.getSeverity())).count());
        metrics.put("warning_alerts_count", alerts.stream().filter(a -> "warning".equals(a.getSeverity())).count());
        metrics.put("unresolved_distress_count", alerts.stream().filter(a -> !a.isResolved()).count());
        metrics.put("peak_gas_levels", Map.of(
            "mq4_methane_ppm", peakMq4,
            "mq2_smoke_ppm", peakMq2,
            "mq7_carbon_monoxide_ppm", peakMq7,
            "temperature_celsius", peakTemp
        ));

        List<Map<String, Object>> ppeItemBreakdown = List.of(
            itemStats("Helmet", ppeLogs, PpeEntryLogEntity::isHelmet),
            itemStats("High-Vis Vest", ppeLogs, PpeEntryLogEntity::isVest),
            itemStats("Gloves", ppeLogs, PpeEntryLogEntity::isGloves),
            itemStats("Safety Boots", ppeLogs, PpeEntryLogEntity::isBoots),
            itemStats("Cap Lamp", ppeLogs, PpeEntryLogEntity::isCapLamp),
            itemStats("Gas Detector", ppeLogs, PpeEntryLogEntity::isGasDetector),
            itemStats("Self-Rescuer", ppeLogs, PpeEntryLogEntity::isSelfRescuer)
        );

        DateTimeFormatter dayLabelFmt = DateTimeFormatter.ofPattern("MMM dd", Locale.US);
        LocalDate today = LocalDate.now(ZoneOffset.UTC);
        List<Map<String, Object>> dailyTrend = new ArrayList<>();
        for (int i = 6; i >= 0; i--) {
            LocalDate day = today.minusDays(i);
            long dayOk = ppeLogs.stream()
                .filter(p -> LocalDate.ofInstant(p.getScannedAt(), ZoneOffset.UTC).equals(day) && p.isCompliant())
                .count();
            long dayBad = ppeLogs.stream()
                .filter(p -> LocalDate.ofInstant(p.getScannedAt(), ZoneOffset.UTC).equals(day) && !p.isCompliant())
                .count();
            dailyTrend.add(Map.of(
                "date", day.toString(),
                "label", day.format(dayLabelFmt),
                "compliant", dayOk,
                "non_compliant", dayBad
            ));
        }

        Map<String, Object> response = new LinkedHashMap<>();
        response.put("report_id", "DGMS-AUDIT-" + Long.toString(System.currentTimeMillis(), 36).toUpperCase());
        response.put("generated_at", Instant.now().toString());
        response.put("filter", Map.of("zone", zone == null ? "all" : zone, "shift", shift == null ? "all" : shift, "period", period == null ? "all" : period));
        response.put("metrics", metrics);
        response.put("ppe_item_breakdown", ppeItemBreakdown);
        response.put("daily_trend", dailyTrend);
        response.put("zone_breakdown", zoneBreakdown);
        response.put("recent_alerts", alerts.stream().limit(10).toList());
        response.put("workers_audit", rosterAudit);
        return response;
    }

    private Map<String, Object> itemStats(String label, List<PpeEntryLogEntity> logs, Predicate<PpeEntryLogEntity> check) {
        long passed = logs.stream().filter(check).count();
        long failed = logs.size() - passed;
        long rate = logs.isEmpty() ? 100 : Math.round((passed * 100.0) / logs.size());
        return Map.of("item", label, "passed", passed, "failed", failed, "rate", rate);
    }

    private List<WorkerEntity> visibleWorkers(MsafePrincipal principal) {
        if (principal.role() == Role.MINE_WORKER) {
            return workerRepository.findByWorkerIdIgnoreCase(principal.id()).map(List::of).orElse(List.of());
        }
        if (principal.role() == Role.SHIFT_INCHARGE && principal.shift() != null) {
            return workerRepository.findAll().stream()
                .filter(w -> PersonnelController.sameShift(principal.shift(), w.getShift()))
                .toList();
        }
        return workerRepository.findAll();
    }
}
