package com.msafe.reporting;

import com.msafe.compliance.PersonnelController;
import com.msafe.domain.AlertEntity;
import com.msafe.domain.EnvironmentReadingEntity;
import com.msafe.domain.HelmetStatusEntity;
import com.msafe.domain.PpeEntryLogEntity;
import com.msafe.domain.Role;
import com.msafe.domain.WearableReadingEntity;
import com.msafe.domain.WorkerEntity;
import com.msafe.domain.repo.AlertRepository;
import com.msafe.domain.repo.EnvironmentReadingRepository;
import com.msafe.domain.repo.HelmetStatusRepository;
import com.msafe.domain.repo.PpeEntryLogRepository;
import com.msafe.domain.repo.UserRoleRepository;
import com.msafe.domain.repo.WearableReadingRepository;
import com.msafe.domain.repo.WorkerRepository;
import com.msafe.security.MsafePrincipal;
import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneOffset;
import java.time.format.DateTimeFormatter;
import java.time.temporal.ChronoUnit;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import java.util.concurrent.ConcurrentHashMap;
import java.util.stream.Collectors;
import org.springframework.stereotype.Service;

@Service
public class StandardReportService {

    public static class ReportException extends RuntimeException {
        public ReportException(String message) { super(message); }
    }

    public record ReportTable(List<String> columns, List<List<String>> rows) {}
    public record ReportSection(String heading, String text, ReportTable table) {}
    public record PreparedBy(String id, String name, String role) {}

    public record Report(
        String id,
        String type,
        String title,
        String period,
        String period_label,
        String generated_at,
        PreparedBy prepared_by,
        String scope,
        List<ReportSection> sections
    ) {}

    private record StoredReport(Report report, String ownerId, String ownerRole) {}

    public static final List<String> REPORT_TYPES = List.of(
        "individual_compliance",
        "shift_safety_report",
        "ppe_compliance_statutory",
        "mine_operations_summary"
    );

    public static final List<String> PERIODS = List.of("daily", "weekly", "monthly", "all");

    public static final Map<String, String> REPORT_TITLES = Map.of(
        "individual_compliance", "Individual Attendance and PPE Compliance Report",
        "shift_safety_report", "Shift Safety Report",
        "ppe_compliance_statutory", "PPE Compliance Statutory Register",
        "mine_operations_summary", "Mine Operations Summary"
    );

    private static final Map<Role, Set<String>> ALLOWED = Map.of(
        Role.MINE_WORKER, Set.of("individual_compliance"),
        Role.SHIFT_INCHARGE, Set.of("individual_compliance", "shift_safety_report"),
        Role.SAFETY_OFFICER, Set.copyOf(REPORT_TYPES),
        Role.MINE_MANAGER, Set.copyOf(REPORT_TYPES)
    );

    public static final Map<Role, String> DEFAULT_REPORT = Map.of(
        Role.MINE_WORKER, "individual_compliance",
        Role.SHIFT_INCHARGE, "shift_safety_report",
        Role.SAFETY_OFFICER, "ppe_compliance_statutory",
        Role.MINE_MANAGER, "mine_operations_summary"
    );

    private static final List<String> ZONES = List.of("zone-a", "zone-b", "zone-c", "zone-d");
    private static final DateTimeFormatter UTC_FMT = DateTimeFormatter.ofPattern("yyyy-MM-dd HH:mm 'UTC'").withZone(ZoneOffset.UTC);

    private final WorkerRepository workerRepository;
    private final UserRoleRepository userRoleRepository;
    private final PpeEntryLogRepository ppeRepository;
    private final AlertRepository alertRepository;
    private final EnvironmentReadingRepository environmentRepository;
    private final WearableReadingRepository wearableRepository;
    private final HelmetStatusRepository helmetRepository;

    private final Map<String, StoredReport> store = new ConcurrentHashMap<>();

    public StandardReportService(
        WorkerRepository workerRepository,
        UserRoleRepository userRoleRepository,
        PpeEntryLogRepository ppeRepository,
        AlertRepository alertRepository,
        EnvironmentReadingRepository environmentRepository,
        WearableReadingRepository wearableRepository,
        HelmetStatusRepository helmetRepository
    ) {
        this.workerRepository = workerRepository;
        this.userRoleRepository = userRoleRepository;
        this.ppeRepository = ppeRepository;
        this.alertRepository = alertRepository;
        this.environmentRepository = environmentRepository;
        this.wearableRepository = wearableRepository;
        this.helmetRepository = helmetRepository;
    }

    public Report buildAndSave(MsafePrincipal viewer, String rawType, String rawPeriod, String workerId, String shift) {
        String type = (rawType == null || rawType.isBlank()) ? DEFAULT_REPORT.get(viewer.role()) : rawType.trim().toLowerCase();
        if (!REPORT_TYPES.contains(type)) {
            throw new ReportException("Unknown report type: " + type);
        }
        if (!ALLOWED.getOrDefault(viewer.role(), Set.of()).contains(type)) {
            throw new ReportException("The " + REPORT_TITLES.get(type) + " is not available to the " + viewer.role().displayName() + " role.");
        }

        String period = (rawPeriod == null || !PERIODS.contains(rawPeriod.toLowerCase())) ? "all" : rawPeriod.toLowerCase();
        Instant since = periodStart(period);
        String periodLabel = switch (period) {
            case "daily" -> "last 24 hours";
            case "weekly" -> "last 7 days";
            case "monthly" -> "last 30 days";
            default -> "all recorded data";
        };

        BuiltBody body = switch (type) {
            case "individual_compliance" -> buildIndividual(viewer, since, workerId);
            case "shift_safety_report" -> buildShift(viewer, since, shift);
            case "ppe_compliance_statutory" -> buildStatutory(since);
            default -> buildOperations(since);
        };

        Report report = new Report(
            UUID.randomUUID().toString(),
            type,
            REPORT_TITLES.get(type),
            period,
            periodLabel,
            Instant.now().toString(),
            new PreparedBy(viewer.id(), viewer.name(), viewer.role().displayName()),
            body.scope(),
            body.sections()
        );

        if (store.size() > 100) {
            String firstKey = store.keySet().stream().findFirst().orElse(null);
            if (firstKey != null) store.remove(firstKey);
        }
        store.put(report.id(), new StoredReport(report, viewer.id(), viewer.role().code()));
        return report;
    }

    public Report getForViewer(String id, MsafePrincipal viewer) {
        StoredReport hit = store.get(id);
        if (hit == null) return null;
        if (!hit.ownerId().equalsIgnoreCase(viewer.id()) || !hit.ownerRole().equals(viewer.role().code())) {
            return null;
        }
        return hit.report();
    }

    public String toCompactText(Report r) {
        StringBuilder sb = new StringBuilder();
        sb.append(r.title()).append(" | scope: ").append(r.scope()).append(" | period: ").append(r.period_label()).append('\n');
        for (ReportSection s : r.sections()) {
            sb.append("## ").append(s.heading()).append('\n');
            if (s.text() != null) sb.append(s.text()).append('\n');
            if (s.table() != null) {
                sb.append(String.join(" | ", s.table().columns())).append('\n');
                List<List<String>> rows = s.table().rows();
                rows.stream().limit(12).forEach(row -> sb.append(String.join(" | ", row)).append('\n'));
                if (rows.size() > 12) sb.append("(").append(rows.size() - 12).append(" more rows in PDF)\n");
            }
        }
        return sb.toString();
    }

    private record BuiltBody(String scope, List<ReportSection> sections) {}

    private BuiltBody buildIndividual(MsafePrincipal viewer, Instant since, String rawWorkerId) {
        String id = (rawWorkerId != null && !rawWorkerId.isBlank()) ? rawWorkerId.trim()
            : (viewer.role() == Role.MINE_WORKER ? viewer.id() : "");
        if (id.isBlank()) throw new ReportException("A worker ID is required for an individual report.");

        WorkerEntity w = workerRepository.findByWorkerIdIgnoreCase(id)
            .orElseThrow(() -> new ReportException("Worker " + id + " was not found."));

        if (viewer.role() == Role.MINE_WORKER && !viewer.id().equalsIgnoreCase(w.getWorkerId())) {
            throw new ReportException("You are not permitted to report on worker " + w.getWorkerId() + ".");
        }
        if (viewer.role() == Role.SHIFT_INCHARGE && viewer.shift() != null && !PersonnelController.sameShift(viewer.shift(), w.getShift())) {
            throw new ReportException("You are not permitted to report on worker " + w.getWorkerId() + " (different shift).");
        }

        List<PpeEntryLogEntity> scans = ppeRepository.findByWorkerIdAndScannedAtAfterOrderByScannedAtDesc(w.getWorkerId(), since);
        List<PpeEntryLogEntity> bad = scans.stream().filter(s -> !s.isCompliant()).toList();
        long compliantDays = scans.stream().filter(PpeEntryLogEntity::isCompliant).map(s -> LocalDate.ofInstant(s.getScannedAt(), ZoneOffset.UTC)).distinct().count();
        long badDays = bad.stream().map(s -> LocalDate.ofInstant(s.getScannedAt(), ZoneOffset.UTC)).distinct().count();
        PpeEntryLogEntity lastBad = bad.isEmpty() ? null : bad.get(0);

        List<AlertEntity> alerts = alertRepository.findByWorkerIdAndCreatedAtAfterOrderByCreatedAtDesc(w.getWorkerId(), since);
        WearableReadingEntity v = wearableRepository.findFirstByWorkerIdOrderByRecordedAtDesc(w.getWorkerId()).orElse(null);
        HelmetStatusEntity h = helmetRepository.findFirstByWorkerIdOrderByRecordedAtDesc(w.getWorkerId()).orElse(null);

        List<ReportSection> sections = new ArrayList<>();
        sections.add(new ReportSection("Worker details", null, new ReportTable(
            List.of("Field", "Value"),
            List.of(
                List.of("Worker ID", w.getWorkerId()),
                List.of("Name", w.getName()),
                List.of("Shift", w.getShift()),
                List.of("Assigned zone", w.getAssignedZone()),
                List.of("Status", w.getStatus()),
                List.of("RFID tag", w.getRfidTag())
            )
        )));

        sections.add(new ReportSection("Entry and compliance summary", null, new ReportTable(
            List.of("Measure", "Value"),
            List.of(
                List.of("PPE entry scans", String.valueOf(scans.size())),
                List.of("Compliant scans", String.valueOf(scans.size() - bad.size())),
                List.of("Non-compliant scans", String.valueOf(bad.size())),
                List.of("Days with compliant entry scan", String.valueOf(compliantDays)),
                List.of("Non-compliance days", String.valueOf(badDays)),
                List.of("Last non-compliance", lastBad == null ? "None on record"
                    : fmt(lastBad.getScannedAt()) + " - missing " + String.join(", ", lastBad.missingItems()))
            )
        )));

        sections.add(new ReportSection("PPE scan log", null, new ReportTable(
            List.of("Time", "Gate", "GPS / Location", "Helmet", "Vest", "Gloves", "Boots", "Result"),
            scans.stream().limit(15).map(l -> List.of(
                fmt(l.getScannedAt()),
                nvl(l.getGateId(), "-"),
                nvl(l.getGeoLocation(), "-"),
                l.isHelmet() ? "yes" : "NO",
                l.isVest() ? "yes" : "NO",
                l.isGloves() ? "yes" : "NO",
                l.isBoots() ? "yes" : "NO",
                l.isCompliant() ? "Compliant" : "Non-compliant"
            )).toList()
        )));

        sections.add(alerts.isEmpty()
            ? new ReportSection("Alerts involving this worker", "No alerts on record in the selected period.", null)
            : new ReportSection("Alerts involving this worker", null, alertTable(alerts)));

        String statusText = v == null
            ? "No wearable reading is on record for this worker."
            : String.format("Latest wearable reading (%s): heart rate %d bpm, SpO2 %d%%, fall %s, SOS %s. Helmet worn: %s.",
                fmt(v.getRecordedAt()), v.getHeartRate(), v.getSpo2(),
                v.isFallDetected() ? "detected" : "not detected",
                v.isSosTriggered() ? "ACTIVE" : "not active",
                h == null ? "unknown" : (h.isHelmetWorn() ? "yes" : "no"));
        sections.add(new ReportSection("Current status", statusText, null));

        return new BuiltBody("Worker " + w.getWorkerId() + " (" + w.getName() + ")", sections);
    }

    private BuiltBody buildShift(MsafePrincipal viewer, Instant since, String shift) {
        String targetShift = (shift != null && !shift.isBlank()) ? shift : viewer.shift();
        List<WorkerEntity> workers = workerRepository.findAll().stream()
            .filter(w -> viewer.role() != Role.SHIFT_INCHARGE || viewer.shift() == null || PersonnelController.sameShift(viewer.shift(), w.getShift()))
            .filter(w -> targetShift == null || targetShift.isBlank() || PersonnelController.sameShift(targetShift, w.getShift()))
            .toList();

        Set<String> ids = workers.stream().map(WorkerEntity::getWorkerId).collect(Collectors.toSet());
        Set<String> zonesInUse = workers.stream().map(WorkerEntity::getAssignedZone).collect(Collectors.toSet());

        List<PpeEntryLogEntity> scans = ppeRepository.findByScannedAtAfterOrderByScannedAtDesc(since).stream()
            .filter(l -> ids.contains(l.getWorkerId())).toList();
        long bad = scans.stream().filter(l -> !l.isCompliant()).count();
        long rate = scans.isEmpty() ? 100 : Math.round(((scans.size() - bad) * 100.0) / scans.size());

        List<AlertEntity> alerts = alertRepository.findByCreatedAtAfterOrderByCreatedAtDesc(since).stream()
            .filter(a -> a.getWorkerId() == null || ids.contains(a.getWorkerId())).toList();

        String scope = (targetShift != null && !targetShift.isBlank()) ? targetShift : "All shifts";
        List<ReportSection> sections = new ArrayList<>();
        sections.add(new ReportSection("Shift overview", null, new ReportTable(
            List.of("Measure", "Value"),
            List.of(
                List.of("Shift", scope),
                List.of("Workers on this shift", String.valueOf(workers.size())),
                List.of("PPE entry scans", String.valueOf(scans.size())),
                List.of("Non-compliant scans", String.valueOf(bad)),
                List.of("Compliance rate", rate + "%"),
                List.of("Alerts in period", String.valueOf(alerts.size())),
                List.of("Critical alerts in period", String.valueOf(alerts.stream().filter(a -> "critical".equals(a.getSeverity())).count()))
            )
        )));

        sections.add(new ReportSection("Worker compliance", null, new ReportTable(
            List.of("Worker", "Name", "Zone", "Scans", "Non-compliant", "Status"),
            workers.stream().map(w -> {
                List<PpeEntryLogEntity> wScans = scans.stream().filter(s -> s.getWorkerId().equals(w.getWorkerId())).toList();
                long wBad = wScans.stream().filter(s -> !s.isCompliant()).count();
                return List.of(w.getWorkerId(), w.getName(), w.getAssignedZone(), String.valueOf(wScans.size()), String.valueOf(wBad), w.getStatus());
            }).toList()
        )));

        sections.add(alerts.isEmpty()
            ? new ReportSection("Alerts in period", "No alerts recorded for this shift in the selected period.", null)
            : new ReportSection("Alerts in period", null, alertTable(alerts)));

        List<List<String>> zoneRows = ZONES.stream()
            .filter(zonesInUse::contains)
            .map(z -> environmentRepository.findFirstByZoneIdOrderByRecordedAtDesc(z).orElse(null))
            .filter(e -> e != null)
            .map(e -> List.of(e.getZoneId(), String.valueOf(e.getMq4()), String.valueOf(e.getMq7()), String.valueOf(e.getMq2()), String.valueOf(e.getTemperature()), e.isFlameDetected() ? "YES" : "no"))
            .toList();
        sections.add(new ReportSection("Latest gas readings for zones in use", null, new ReportTable(
            List.of("Zone", "Methane MQ4", "CO MQ7", "Smoke MQ2", "Temp C", "Flame"), zoneRows
        )));

        return new BuiltBody(scope, sections);
    }

    private BuiltBody buildStatutory(Instant since) {
        List<PpeEntryLogEntity> logs = ppeRepository.findByScannedAtAfterOrderByScannedAtDesc(since);
        List<PpeEntryLogEntity> bad = logs.stream().filter(l -> !l.isCompliant()).toList();
        long rate = logs.isEmpty() ? 100 : Math.round(((logs.size() - bad.size()) * 100.0) / logs.size());

        Map<String, Long> perWorker = bad.stream().collect(Collectors.groupingBy(PpeEntryLogEntity::getWorkerId, Collectors.counting()));
        List<Map.Entry<String, Long>> repeat = perWorker.entrySet().stream()
            .filter(e -> e.getValue() >= 2)
            .sorted(Map.Entry.<String, Long>comparingByValue().reversed())
            .toList();

        List<ReportSection> sections = new ArrayList<>();
        sections.add(new ReportSection("Compliance totals", null, new ReportTable(
            List.of("Measure", "Value"),
            List.of(
                List.of("PPE entry scans", String.valueOf(logs.size())),
                List.of("Compliant scans", String.valueOf(logs.size() - bad.size())),
                List.of("Non-compliant scans", String.valueOf(bad.size())),
                List.of("Compliance rate", rate + "%"),
                List.of("Workers with a violation", String.valueOf(perWorker.size()))
            )
        )));

        sections.add(bad.isEmpty()
            ? new ReportSection("Non-compliance register", "No non-compliant entry scans were recorded in the selected period.", null)
            : new ReportSection("Non-compliance register", null, new ReportTable(
                List.of("Time", "Worker", "Name", "Gate", "Missing items", "Note"),
                bad.stream().limit(40).map(l -> List.of(
                    fmt(l.getScannedAt()), l.getWorkerId(), l.getWorkerName(), nvl(l.getGateId(), "-"),
                    String.join(", ", l.missingItems()), nvl(l.getIncidentReason(), "-")
                )).toList()
            )));

        sections.add(repeat.isEmpty()
            ? new ReportSection("Repeat offenders (two or more non-compliant scans)", "No worker has two or more non-compliant scans in the selected period.", null)
            : new ReportSection("Repeat offenders (two or more non-compliant scans)", null, new ReportTable(
                List.of("Worker", "Name", "Non-compliant scans"),
                repeat.stream().map(e -> List.of(
                    e.getKey(),
                    workerRepository.findByWorkerIdIgnoreCase(e.getKey()).map(WorkerEntity::getName).orElse(e.getKey()),
                    String.valueOf(e.getValue())
                )).toList()
            )));

        sections.add(new ReportSection(
            "Basis of this register",
            "Generated from PPE entry scans stored by M-SAFE (SIH 25182). Supports DGMS Rule 181 & Form IV-B statutory recordkeeping.",
            null
        ));

        return new BuiltBody("All workers, all shifts", sections);
    }

    private BuiltBody buildOperations(Instant since) {
        List<WorkerEntity> workers = workerRepository.findAll();
        List<PpeEntryLogEntity> logs = ppeRepository.findByScannedAtAfterOrderByScannedAtDesc(since);
        long bad = logs.stream().filter(l -> !l.isCompliant()).count();
        long rate = logs.isEmpty() ? 100 : Math.round(((logs.size() - bad) * 100.0) / logs.size());
        List<AlertEntity> alerts = alertRepository.findByCreatedAtAfterOrderByCreatedAtDesc(since);
        List<EnvironmentReadingEntity> env = environmentRepository.findByRecordedAtAfterOrderByRecordedAtDesc(since);
        long staffCount = userRoleRepository.findByRoleNot(Role.MINE_WORKER.code()).size();

        List<ReportSection> sections = new ArrayList<>();
        sections.add(new ReportSection("Headcount and compliance", null, new ReportTable(
            List.of("Measure", "Value"),
            List.of(
                List.of("Registered workers", String.valueOf(workers.size())),
                List.of("Active workers", String.valueOf(workers.stream().filter(w -> "active".equalsIgnoreCase(w.getStatus())).count())),
                List.of("Supervisory staff", String.valueOf(staffCount)),
                List.of("PPE entry scans", String.valueOf(logs.size())),
                List.of("Non-compliant scans", String.valueOf(bad)),
                List.of("Compliance rate", rate + "%")
            )
        )));

        Map<String, Long> byType = alerts.stream().collect(Collectors.groupingBy(AlertEntity::getType, Collectors.counting()));
        List<List<String>> alertRows = new ArrayList<>(List.of(
            List.of("Alerts in period", String.valueOf(alerts.size())),
            List.of("Critical", String.valueOf(alerts.stream().filter(a -> "critical".equals(a.getSeverity())).count())),
            List.of("Warning", String.valueOf(alerts.stream().filter(a -> "warning".equals(a.getSeverity())).count())),
            List.of("Unresolved", String.valueOf(alerts.stream().filter(a -> !a.isResolved()).count()))
        ));
        byType.entrySet().stream().sorted(Map.Entry.comparingByKey())
            .forEach(e -> alertRows.add(List.of("Type: " + e.getKey(), String.valueOf(e.getValue()))));
        sections.add(new ReportSection("Alerts", null, new ReportTable(List.of("Measure", "Value"), alertRows)));

        List<List<String>> zonePeakRows = ZONES.stream().map(z -> {
            List<EnvironmentReadingEntity> zr = env.stream().filter(x -> z.equalsIgnoreCase(x.getZoneId())).toList();
            if (zr.isEmpty()) return List.of(z, "-", "-", "-", "0");
            double maxMq4 = zr.stream().mapToDouble(EnvironmentReadingEntity::getMq4).max().orElse(0);
            double maxMq7 = zr.stream().mapToDouble(EnvironmentReadingEntity::getMq7).max().orElse(0);
            double maxTemp = zr.stream().mapToDouble(EnvironmentReadingEntity::getTemperature).max().orElse(0);
            return List.of(z, String.valueOf(maxMq4), String.valueOf(maxMq7), String.valueOf(maxTemp), String.valueOf(zr.size()));
        }).toList();
        sections.add(new ReportSection("Peak gas readings by zone", null, new ReportTable(
            List.of("Zone", "Peak methane MQ4", "Peak CO MQ7", "Peak temp C", "Readings"), zonePeakRows
        )));

        sections.add(new ReportSection("Workers by zone", null, new ReportTable(
            List.of("Zone", "Workers"),
            ZONES.stream().map(z -> List.of(z, String.valueOf(workers.stream().filter(w -> z.equalsIgnoreCase(w.getAssignedZone())).count()))).toList()
        )));

        return new BuiltBody("Entire mine", sections);
    }

    private ReportTable alertTable(List<AlertEntity> alerts) {
        return new ReportTable(
            List.of("Time", "Severity", "Type", "Worker", "Zone", "Message"),
            alerts.stream().limit(25).map(a -> List.of(
                fmt(a.getCreatedAt()), a.getSeverity(), a.getType(), nvl(a.getWorkerId(), "-"), nvl(a.getZoneId(), "-"),
                a.getMessage().length() > 90 ? a.getMessage().substring(0, 90) : a.getMessage()
            )).toList()
        );
    }

    private static Instant periodStart(String period) {
        return switch (period) {
            case "daily" -> Instant.now().minus(1, ChronoUnit.DAYS);
            case "weekly" -> Instant.now().minus(7, ChronoUnit.DAYS);
            case "monthly" -> Instant.now().minus(30, ChronoUnit.DAYS);
            default -> Instant.EPOCH;
        };
    }

    private static String fmt(Instant i) { return i == null ? "-" : UTC_FMT.format(i); }
    private static String nvl(String s, String d) { return (s == null || s.isBlank()) ? d : s; }
}
