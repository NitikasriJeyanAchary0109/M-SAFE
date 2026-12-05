package com.msafe.compliance;

import com.msafe.domain.AttendanceRecordEntity;
import com.msafe.domain.PpeEntryLogEntity;
import com.msafe.domain.Role;
import com.msafe.domain.UserRoleEntity;
import com.msafe.domain.WearableReadingEntity;
import com.msafe.domain.WorkerEntity;
import com.msafe.domain.repo.AttendanceRecordRepository;
import com.msafe.domain.repo.HelmetStatusRepository;
import com.msafe.domain.repo.PpeEntryLogRepository;
import com.msafe.domain.repo.UserRoleRepository;
import com.msafe.domain.repo.WearableReadingRepository;
import com.msafe.domain.repo.WorkerRepository;
import com.msafe.security.MsafePrincipal;
import com.msafe.security.ProfileService;
import java.time.LocalDate;
import java.time.ZoneOffset;
import java.time.format.DateTimeFormatter;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.UUID;
import java.util.concurrent.ThreadLocalRandom;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PatchMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;
import org.springframework.web.server.ResponseStatusException;

@RestController
@RequestMapping("/api")
public class PersonnelController {

    public record CreateWorkerRequest(
        String worker_id,
        String name,
        String rfid_tag,
        String shift,
        String assigned_zone,
        String contact_number,
        String photo_url,
        String helmet_device_id,
        String wearable_device_id,
        String dob,
        String blood_group,
        String address,
        String working_area,
        String designation
    ) {}

    public record UpdateWorkerStatusRequest(String status) {}

    public record CreateStaffRequest(
        String role,
        String staff_id,
        String name,
        String phone,
        String dob,
        String blood_group,
        String address,
        String shift,
        String working_area,
        String email,
        String designation
    ) {}

    private final WorkerRepository workerRepository;
    private final UserRoleRepository userRoleRepository;
    private final PpeEntryLogRepository ppeRepository;
    private final AttendanceRecordRepository attendanceRepository;
    private final WearableReadingRepository wearableRepository;
    private final HelmetStatusRepository helmetRepository;
    private final ProfileService profileService;
    private final PredictiveAnalyticsService analyticsService;

    public PersonnelController(
        WorkerRepository workerRepository,
        UserRoleRepository userRoleRepository,
        PpeEntryLogRepository ppeRepository,
        AttendanceRecordRepository attendanceRepository,
        WearableReadingRepository wearableRepository,
        HelmetStatusRepository helmetRepository,
        ProfileService profileService,
        PredictiveAnalyticsService analyticsService
    ) {
        this.workerRepository = workerRepository;
        this.userRoleRepository = userRoleRepository;
        this.ppeRepository = ppeRepository;
        this.attendanceRepository = attendanceRepository;
        this.wearableRepository = wearableRepository;
        this.helmetRepository = helmetRepository;
        this.profileService = profileService;
        this.analyticsService = analyticsService;
    }

    @GetMapping("/workers")
    public Map<String, Object> listWorkers(
        @RequestParam(required = false) String zone,
        @RequestParam(required = false) String status,
        @AuthenticationPrincipal MsafePrincipal principal
    ) {
        List<WorkerEntity> workers = visibleWorkers(principal).stream()
            .filter(w -> zone == null || zone.isBlank() || zone.equalsIgnoreCase(w.getAssignedZone()))
            .filter(w -> status == null || status.isBlank() || status.equalsIgnoreCase(w.getStatus()))
            .toList();

        List<Map<String, Object>> enriched = workers.stream().map(w -> {
            Map<String, Object> m = new LinkedHashMap<>();
            m.put("worker_id", w.getWorkerId());
            m.put("name", w.getName());
            m.put("rfid_tag", w.getRfidTag());
            m.put("shift", w.getShift());
            m.put("assigned_zone", w.getAssignedZone());
            m.put("status", w.getStatus());
            m.put("designation", w.getDesignation());
            m.put("latest_wearable", wearableRepository.findFirstByWorkerIdOrderByRecordedAtDesc(w.getWorkerId()).orElse(null));
            m.put("latest_ppe", ppeRepository.findFirstByWorkerIdOrderByScannedAtDesc(w.getWorkerId()).orElse(null));
            m.put("latest_helmet", helmetRepository.findFirstByWorkerIdOrderByRecordedAtDesc(w.getWorkerId()).orElse(null));
            return m;
        }).toList();

        return Map.of("count", enriched.size(), "workers", enriched);
    }

    @PostMapping("/workers")
    public ResponseEntity<Map<String, Object>> createWorker(
        @RequestBody CreateWorkerRequest req,
        @AuthenticationPrincipal MsafePrincipal principal
    ) {
        if (!principal.isOfficerOrManager()) {
            throw new ResponseStatusException(HttpStatus.FORBIDDEN, "Only Safety Officers or Mine Managers can create workers.");
        }
        if (isBlank(req.name()) || isBlank(req.assigned_zone()) || isBlank(req.shift())) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Missing required fields: name, assigned_zone, shift");
        }

        String wid = !isBlank(req.worker_id())
            ? req.worker_id().trim().toUpperCase()
            : "WM-" + ThreadLocalRandom.current().nextInt(1000, 9999);
        String rfid = !isBlank(req.rfid_tag())
            ? req.rfid_tag().trim().toUpperCase()
            : "RFID-" + wid;

        if (workerRepository.existsByWorkerIdIgnoreCase(wid) || userRoleRepository.existsByStaffIdIgnoreCase(wid)) {
            throw new ResponseStatusException(HttpStatus.CONFLICT, "ID '" + wid + "' already exists.");
        }
        if (workerRepository.existsByRfidTagIgnoreCase(rfid)) {
            throw new ResponseStatusException(HttpStatus.CONFLICT, "RFID tag '" + rfid + "' is already assigned.");
        }

        WorkerEntity w = new WorkerEntity();
        w.setWorkerId(wid);
        w.setName(req.name().trim());
        w.setRfidTag(rfid);
        w.setShift(req.shift().trim());
        w.setAssignedZone(req.assigned_zone().trim().toLowerCase());
        w.setContactNumber(nonNull(req.contact_number()));
        w.setPhotoUrl(nonNull(req.photo_url()));
        w.setHelmetDeviceId(!isBlank(req.helmet_device_id()) ? req.helmet_device_id().trim() : "HLM-" + wid);
        w.setWearableDeviceId(!isBlank(req.wearable_device_id()) ? req.wearable_device_id().trim() : "ESP32-" + wid);
        w.setStatus("active");
        w.setDob(nonNull(req.dob()));
        w.setBloodGroup(nonNull(req.blood_group()));
        w.setAddress(nonNull(req.address()));
        w.setWorkingArea(!isBlank(req.working_area()) ? req.working_area().trim() : w.getAssignedZone().toUpperCase().replace("-", " "));
        w.setDesignation(!isBlank(req.designation()) ? req.designation().trim() : "Mine Worker");

        WorkerEntity saved = workerRepository.save(w);
        return ResponseEntity.status(HttpStatus.CREATED).body(Map.of(
            "success", true,
            "message", "Worker " + saved.getName() + " enrolled in M-SAFE.",
            "worker", saved
        ));
    }

    @PatchMapping("/workers/{id}/status")
    public Map<String, Object> updateWorkerStatus(
        @PathVariable String id,
        @RequestBody UpdateWorkerStatusRequest req,
        @AuthenticationPrincipal MsafePrincipal principal
    ) {
        if (!principal.isOfficerOrManager()) {
            throw new ResponseStatusException(HttpStatus.FORBIDDEN, "Only Safety Officers or Mine Managers can change worker status.");
        }
        if (req.status() == null || !List.of("active", "inactive", "on_leave").contains(req.status())) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Status must be active, inactive, or on_leave.");
        }
        WorkerEntity w = workerRepository.findByWorkerIdIgnoreCase(id)
            .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Worker " + id + " not found."));
        w.setStatus(req.status());
        workerRepository.save(w);
        return Map.of("success", true, "worker_id", w.getWorkerId(), "status", w.getStatus());
    }

    @GetMapping({"/worker/{id}/status-summary", "/worker/status-summary"})
    public Map<String, Object> workerStatusSummary(
        @PathVariable(required = false) String id,
        @RequestParam(name = "id", required = false) String queryId,
        @AuthenticationPrincipal MsafePrincipal principal
    ) {
        String targetId = !isBlank(id) ? id : (!isBlank(queryId) ? queryId : principal.id());
        if (principal.role() == Role.MINE_WORKER && !principal.id().equalsIgnoreCase(targetId)) {
            throw new ResponseStatusException(HttpStatus.FORBIDDEN, "Workers can only inspect their own summary.");
        }

        WorkerEntity worker = workerRepository.findByWorkerIdIgnoreCase(targetId)
            .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Worker " + targetId + " not found."));

        if (principal.role() == Role.SHIFT_INCHARGE && principal.shift() != null
            && !sameShift(principal.shift(), worker.getShift())) {
            throw new ResponseStatusException(HttpStatus.FORBIDDEN, "Shift In-Charge can only view workers on their own shift.");
        }

        WearableReadingEntity wearable = wearableRepository.findFirstByWorkerIdOrderByRecordedAtDesc(worker.getWorkerId()).orElse(null);
        String healthStatus = "NORMAL";
        String healthLabel = "HEALTH NORMAL";
        String healthSeverity = "safe";
        String healthMessage = "All personal vitals nominal • Subterranean safety parameters clear";

        if (wearable != null) {
            if (wearable.isSosTriggered()) {
                healthStatus = "ATTENTION_NEEDED";
                healthLabel = "HEALTH ATTENTION NEEDED";
                healthSeverity = "critical";
                healthMessage = "Emergency SOS broadcast active • Supervisors notified";
            } else if (wearable.isFallDetected()) {
                healthStatus = "ATTENTION_NEEDED";
                healthLabel = "HEALTH ATTENTION NEEDED";
                healthSeverity = "critical";
                healthMessage = "Impact/Fall movement detected • Stay calm, check in with supervisor";
            } else if (wearable.getHeartRate() > 115 || wearable.getHeartRate() < 50 || wearable.getSpo2() < 92) {
                healthStatus = "ATTENTION_NEEDED";
                healthLabel = "HEALTH ATTENTION NEEDED";
                healthSeverity = "warning";
                healthMessage = "Elevated physiological pace • Rest in cool ventilated crosscut";
            }
        }

        LocalDate today = LocalDate.now(ZoneOffset.UTC);
        List<AttendanceRecordEntity> attRecords = attendanceRepository.findByWorkerIdOrderByAttendanceDateDesc(worker.getWorkerId());
        AttendanceRecordEntity todayAtt = attRecords.stream()
            .filter(a -> today.equals(a.getAttendanceDate()))
            .findFirst()
            .orElse(null);

        Map<String, Object> attendanceToday = new LinkedHashMap<>();
        if (todayAtt != null) {
            attendanceToday.put("marked", true);
            attendanceToday.put("status", "Marked Present");
            attendanceToday.put("entry_time", DateTimeFormatter.ofPattern("HH:mm 'UTC'").withZone(ZoneOffset.UTC).format(todayAtt.getEntryTime()));
            attendanceToday.put("gate", todayAtt.getGateId());
            attendanceToday.put("geo_location", todayAtt.getGeoLocation());
        } else {
            attendanceToday.put("marked", false);
            attendanceToday.put("status", "Not yet marked");
            attendanceToday.put("entry_time", null);
            attendanceToday.put("gate", null);
            attendanceToday.put("geo_location", null);
        }

        List<PpeEntryLogEntity> logs = ppeRepository.findByWorkerIdOrderByScannedAtDesc(worker.getWorkerId());
        long compliantDays = logs.stream()
            .filter(PpeEntryLogEntity::isCompliant)
            .map(l -> LocalDate.ofInstant(l.getScannedAt(), ZoneOffset.UTC))
            .distinct()
            .count();
        long daysPresent = Math.max(attRecords.size(), compliantDays);

        List<PpeEntryLogEntity> badLogs = logs.stream().filter(l -> !l.isCompliant()).toList();
        long nonComplianceDays = badLogs.stream()
            .map(l -> LocalDate.ofInstant(l.getScannedAt(), ZoneOffset.UTC))
            .distinct()
            .count();

        String lastReason = "No violations on record";
        if (!badLogs.isEmpty()) {
            PpeEntryLogEntity last = badLogs.get(0);
            String dateStr = DateTimeFormatter.ofPattern("MMM d", Locale.US).withZone(ZoneOffset.UTC).format(last.getScannedAt());
            List<String> missing = last.missingItems();
            lastReason = (missing.isEmpty() ? "Gear" : String.join(" & ", missing)) + " missing — " + dateStr;
        }

        Map<String, Object> result = new LinkedHashMap<>();
        result.put("worker_id", worker.getWorkerId());
        result.put("name", worker.getName());
        result.put("rfid_tag", worker.getRfidTag());
        result.put("shift", worker.getShift());
        result.put("assigned_zone", worker.getAssignedZone());
        result.put("health", Map.of(
            "status", healthStatus,
            "label", healthLabel,
            "severity", healthSeverity,
            "message", healthMessage
        ));
        result.put("attendance_today", attendanceToday);
        result.put("attendance_summary", Map.of(
            "days_present", daysPresent,
            "days_absent", Math.max(0, 30 - daysPresent),
            "cycle_name", "Rolling 30-Day Cycle"
        ));
        result.put("ppe_compliance_record", Map.of(
            "non_compliance_days", nonComplianceDays,
            "last_incident_reason", lastReason,
            "status", nonComplianceDays == 0 ? "Exemplary" : (nonComplianceDays >= 2 ? "Needs Follow-up" : "Good Standing")
        ));
        result.put("ppe_today_verified", todayAtt != null);
        result.put("achievements", analyticsService.computeWorkerBadges(worker));
        return result;
    }

    @GetMapping("/staff")
    public Map<String, Object> listStaff(
        @RequestParam(required = false) String role,
        @AuthenticationPrincipal MsafePrincipal principal
    ) {
        if (!principal.isOfficerOrManager()) {
            throw new ResponseStatusException(HttpStatus.FORBIDDEN, "Only Safety Officers or Mine Managers can view the staff directory.");
        }
        List<ProfileService.UserProfileDto> list = userRoleRepository.findByRoleNot(Role.MINE_WORKER.code()).stream()
            .filter(r -> isBlank(role) || role.equalsIgnoreCase(r.getRole()))
            .map(r -> Role.fromCode(r.getRole())
                .flatMap(parsed -> profileService.findProfile(parsed, r.getStaffId()))
                .orElse(null))
            .filter(p -> p != null)
            .toList();
        return Map.of("count", list.size(), "staff", list);
    }

    @PostMapping("/staff")
    public ResponseEntity<Map<String, Object>> createStaff(
        @RequestBody CreateStaffRequest req,
        @AuthenticationPrincipal MsafePrincipal principal
    ) {
        Role requestedRole = Role.fromCode(req.role())
            .filter(r -> r == Role.SHIFT_INCHARGE || r == Role.SAFETY_OFFICER)
            .orElseThrow(() -> new ResponseStatusException(HttpStatus.BAD_REQUEST, "role must be shift_incharge or safety_officer"));

        if (requestedRole == Role.SAFETY_OFFICER && principal.role() != Role.MINE_MANAGER) {
            throw new ResponseStatusException(HttpStatus.FORBIDDEN, "Only a Mine Manager can create Safety Officer accounts.");
        }
        if (requestedRole == Role.SHIFT_INCHARGE && !principal.isOfficerOrManager()) {
            throw new ResponseStatusException(HttpStatus.FORBIDDEN, "Only Safety Officers or Mine Managers can create Shift In-Charge accounts.");
        }
        if (isBlank(req.staff_id()) || isBlank(req.name())) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Missing required fields: staff_id, name");
        }

        String sid = req.staff_id().trim().toUpperCase();
        if (userRoleRepository.existsByStaffIdIgnoreCase(sid) || workerRepository.existsByWorkerIdIgnoreCase(sid)) {
            throw new ResponseStatusException(HttpStatus.CONFLICT, "ID '" + sid + "' already exists.");
        }
        String email = !isBlank(req.email()) ? req.email().trim().toLowerCase() : sid.toLowerCase() + "@msafe.mine";
        if (userRoleRepository.existsByEmailIgnoreCase(email)) {
            throw new ResponseStatusException(HttpStatus.CONFLICT, "Email '" + email + "' already exists.");
        }

        UserRoleEntity entity = new UserRoleEntity();
        entity.setId(UUID.randomUUID());
        entity.setStaffId(sid);
        entity.setEmail(email);
        entity.setName(req.name().trim());
        entity.setRole(requestedRole.code());
        entity.setShift(nonNull(req.shift()));
        entity.setPhone(nonNull(req.phone()));
        entity.setDob(nonNull(req.dob()));
        entity.setBloodGroup(nonNull(req.blood_group()));
        entity.setAddress(nonNull(req.address()));
        entity.setWorkingArea(nonNull(req.working_area()));
        entity.setDesignation(!isBlank(req.designation()) ? req.designation().trim() : requestedRole.displayName());
        userRoleRepository.save(entity);

        return ResponseEntity.status(HttpStatus.CREATED).body(Map.of(
            "success", true,
            "staff", profileService.findProfile(requestedRole, sid).orElseThrow()
        ));
    }

    private List<WorkerEntity> visibleWorkers(MsafePrincipal principal) {
        if (principal.role() == Role.MINE_WORKER) {
            return workerRepository.findByWorkerIdIgnoreCase(principal.id()).map(List::of).orElse(List.of());
        }
        if (principal.role() == Role.SHIFT_INCHARGE && principal.shift() != null) {
            return workerRepository.findAll().stream()
                .filter(w -> sameShift(principal.shift(), w.getShift()))
                .toList();
        }
        return workerRepository.findAll();
    }

    public static boolean sameShift(String a, String b) {
        return shiftTag(a).equals(shiftTag(b));
    }

    private static String shiftTag(String s) {
        if (s == null) return "";
        String lower = s.toLowerCase();
        if (lower.contains("shift a")) return "shift a";
        if (lower.contains("shift b")) return "shift b";
        if (lower.contains("shift c")) return "shift c";
        return lower.trim();
    }

    private static boolean isBlank(String s) { return s == null || s.isBlank(); }
    private static String nonNull(String s) { return s == null ? "" : s.trim(); }
}
