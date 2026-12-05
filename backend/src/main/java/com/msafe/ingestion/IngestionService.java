package com.msafe.ingestion;

import com.msafe.domain.AlertEntity;
import com.msafe.domain.AttendanceRecordEntity;
import com.msafe.domain.EnvironmentReadingEntity;
import com.msafe.domain.HelmetStatusEntity;
import com.msafe.domain.PpeEntryLogEntity;
import com.msafe.domain.WearableReadingEntity;
import com.msafe.domain.WorkerEntity;
import com.msafe.domain.repo.AlertRepository;
import com.msafe.domain.repo.AttendanceRecordRepository;
import com.msafe.domain.repo.EnvironmentReadingRepository;
import com.msafe.domain.repo.HelmetStatusRepository;
import com.msafe.domain.repo.PpeEntryLogRepository;
import com.msafe.domain.repo.WearableReadingRepository;
import com.msafe.domain.repo.WorkerRepository;
import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneOffset;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;
import org.springframework.messaging.simp.SimpMessagingTemplate;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class IngestionService {

    public record PpeScanRequest(
        String scan_id,
        String id,
        String worker_id,
        String worker_name,
        Boolean helmet,
        Boolean vest,
        Boolean gloves,
        Boolean boots,
        Boolean cap_lamp,
        Boolean gas_detector,
        Boolean self_rescuer,
        Double face_confidence,
        String gate_id,
        Double gps_lat,
        Double gps_lng,
        String geo_location,
        String incident_reason,
        String timestamp
    ) {}

    public record PpeScanResult(
        boolean success,
        boolean duplicate,
        boolean compliant,
        boolean access_granted,
        boolean attendance_marked,
        List<String> missing_items,
        UUID id,
        String worker_id,
        String gate_id,
        String geo_location,
        String timestamp
    ) {}

    public record WearableRequest(
        String event_id,
        String worker_id,
        String worker_name,
        Integer heart_rate,
        Integer spo2,
        Double accel_x,
        Double accel_y,
        Double accel_z,
        Boolean fall_detected,
        Boolean sos_triggered,
        Mpu6050Payload mpu6050,
        String timestamp
    ) {
        public record Mpu6050Payload(Double accel_x, Double accel_y, Double accel_z, Boolean fall_detected) {}
    }

    public record HelmetRequest(String worker_id, String worker_name, Boolean helmet_worn, String timestamp) {}

    public record EnvironmentRequest(
        String zone_id,
        Double mq2,
        Double mq4,
        Double mq7,
        Double mq9,
        Double mq135,
        Double temperature,
        Boolean flame_detected,
        String timestamp
    ) {}

    private final WorkerRepository workerRepository;
    private final PpeEntryLogRepository ppeEntryLogRepository;
    private final AttendanceRecordRepository attendanceRepository;
    private final HelmetStatusRepository helmetStatusRepository;
    private final WearableReadingRepository wearableReadingRepository;
    private final EnvironmentReadingRepository environmentReadingRepository;
    private final AlertRepository alertRepository;
    private final AlertEvaluationService alertEvaluationService;
    private final SimpMessagingTemplate messagingTemplate;

    public IngestionService(
        WorkerRepository workerRepository,
        PpeEntryLogRepository ppeEntryLogRepository,
        AttendanceRecordRepository attendanceRepository,
        HelmetStatusRepository helmetStatusRepository,
        WearableReadingRepository wearableReadingRepository,
        EnvironmentReadingRepository environmentReadingRepository,
        AlertRepository alertRepository,
        AlertEvaluationService alertEvaluationService,
        SimpMessagingTemplate messagingTemplate
    ) {
        this.workerRepository = workerRepository;
        this.ppeEntryLogRepository = ppeEntryLogRepository;
        this.attendanceRepository = attendanceRepository;
        this.helmetStatusRepository = helmetStatusRepository;
        this.wearableReadingRepository = wearableReadingRepository;
        this.environmentReadingRepository = environmentReadingRepository;
        this.alertRepository = alertRepository;
        this.alertEvaluationService = alertEvaluationService;
        this.messagingTemplate = messagingTemplate;
    }

    @Transactional
    public PpeScanResult ingestPpeScan(PpeScanRequest req, boolean offlineSynced) {
        String extId = nonBlank(req.scan_id(), req.id());
        if (extId != null) {
            Optional<PpeEntryLogEntity> dup = ppeEntryLogRepository.findByExternalScanId(extId);
            if (dup.isPresent()) {
                PpeEntryLogEntity existing = dup.get();
                return new PpeScanResult(
                    true, true, existing.isCompliant(), existing.isAccessGranted(), existing.isCompliant(),
                    existing.missingItems(), existing.getId(), existing.getWorkerId(),
                    existing.getGateId(), existing.getGeoLocation(), existing.getScannedAt().toString()
                );
            }
        }

        String workerId = nonBlank(req.worker_id(), "UNKNOWN");
        String workerName = nonBlank(req.worker_name(), workerId);
        WorkerEntity worker = ensureWorker(workerId, workerName);

        boolean helmet = Boolean.TRUE.equals(req.helmet() != null ? req.helmet() : Boolean.TRUE);
        boolean vest = Boolean.TRUE.equals(req.vest() != null ? req.vest() : Boolean.TRUE);
        boolean gloves = Boolean.TRUE.equals(req.gloves() != null ? req.gloves() : Boolean.TRUE);
        boolean boots = Boolean.TRUE.equals(req.boots() != null ? req.boots() : Boolean.TRUE);
        boolean capLamp = req.cap_lamp() == null || req.cap_lamp();
        boolean gasDetector = req.gas_detector() == null || req.gas_detector();
        boolean selfRescuer = req.self_rescuer() == null || req.self_rescuer();

        boolean compliant = helmet && vest && gloves && boots && capLamp && gasDetector && selfRescuer;
        Instant scannedAt = parseTime(req.timestamp());
        String gateId = nonBlank(req.gate_id(), "Turnstile-01");
        String geoLocation = nonBlank(req.geo_location(), "Portal 01 Incline Shaft [23.795°N, 86.430°E]");

        PpeEntryLogEntity entity = new PpeEntryLogEntity();
        entity.setExternalScanId(extId);
        entity.setWorkerId(worker.getWorkerId());
        entity.setWorkerName(worker.getName());
        entity.setHelmet(helmet);
        entity.setVest(vest);
        entity.setGloves(gloves);
        entity.setBoots(boots);
        entity.setCapLamp(capLamp);
        entity.setGasDetector(gasDetector);
        entity.setSelfRescuer(selfRescuer);
        entity.setCompliant(compliant);
        entity.setAccessGranted(compliant);
        entity.setFaceConfidence(req.face_confidence());
        entity.setGateId(gateId);
        entity.setGpsLat(req.gps_lat());
        entity.setGpsLng(req.gps_lng());
        entity.setGeoLocation(geoLocation);
        entity.setOfflineSynced(offlineSynced);
        entity.setScannedAt(scannedAt);

        List<String> missing = entity.missingItems();
        if (!compliant) {
            entity.setIncidentReason(nonBlank(req.incident_reason(), "Missing PPE: " + String.join(", ", missing)));
        } else {
            entity.setIncidentReason(null);
        }

        PpeEntryLogEntity saved = ppeEntryLogRepository.save(entity);

        boolean attendanceMarked = false;
        if (compliant) {
            attendanceMarked = markAttendance(worker, saved);
        } else {
            alertEvaluationService.evaluatePpeEntry(saved, worker.getAssignedZone());
        }

        messagingTemplate.convertAndSend("/topic/workers/" + worker.getWorkerId(), Map.of(
            "event", "PPE_SCAN",
            "worker_id", worker.getWorkerId(),
            "compliant", compliant,
            "access_granted", compliant,
            "missing_items", missing,
            "timestamp", saved.getScannedAt().toString()
        ));

        return new PpeScanResult(
            true, false, compliant, compliant, attendanceMarked,
            missing, saved.getId(), worker.getWorkerId(), gateId, geoLocation, saved.getScannedAt().toString()
        );
    }

    @Transactional
    public List<PpeScanResult> ingestPpeScanBatch(List<PpeScanRequest> scans) {
        List<PpeScanResult> results = new ArrayList<>(scans.size());
        for (PpeScanRequest scan : scans) {
            results.add(ingestPpeScan(scan, true));
        }
        return results;
    }

    @Transactional
    public WearableReadingEntity ingestWearable(WearableRequest req) {
        if (req.event_id() != null && !req.event_id().isBlank()) {
            var existing = wearableReadingRepository.findByExternalEventId(req.event_id());
            if (existing.isPresent()) return existing.get();
        }
        String workerId = nonBlank(req.worker_id(), "UNKNOWN");
        String workerName = nonBlank(req.worker_name(), workerId);
        WorkerEntity worker = ensureWorker(workerId, workerName);

        var mpu = req.mpu6050();
        double ax = req.accel_x() != null ? req.accel_x() : (mpu != null && mpu.accel_x() != null ? mpu.accel_x() : 0.0);
        double ay = req.accel_y() != null ? req.accel_y() : (mpu != null && mpu.accel_y() != null ? mpu.accel_y() : 0.0);
        double az = req.accel_z() != null ? req.accel_z() : (mpu != null && mpu.accel_z() != null ? mpu.accel_z() : 1.0);
        boolean fall = Boolean.TRUE.equals(req.fall_detected()) || (mpu != null && Boolean.TRUE.equals(mpu.fall_detected()));
        boolean sos = Boolean.TRUE.equals(req.sos_triggered());

        WearableReadingEntity reading = new WearableReadingEntity();
        reading.setExternalEventId(req.event_id());
        reading.setWorkerId(worker.getWorkerId());
        reading.setWorkerName(worker.getName());
        reading.setHeartRate(req.heart_rate() != null ? req.heart_rate() : 75);
        reading.setSpo2(req.spo2() != null ? req.spo2() : 98);
        reading.setAccelX(ax);
        reading.setAccelY(ay);
        reading.setAccelZ(az);
        reading.setFallDetected(fall);
        reading.setSosTriggered(sos);
        reading.setRecordedAt(parseTime(req.timestamp()));

        WearableReadingEntity saved = wearableReadingRepository.save(reading);
        alertEvaluationService.evaluateWearable(saved, worker.getAssignedZone());
        messagingTemplate.convertAndSend("/topic/workers/" + worker.getWorkerId(), saved);
        return saved;
    }

    @Transactional
    public HelmetStatusEntity ingestHelmet(HelmetRequest req) {
        String workerId = nonBlank(req.worker_id(), "UNKNOWN");
        String workerName = nonBlank(req.worker_name(), workerId);
        WorkerEntity worker = ensureWorker(workerId, workerName);

        HelmetStatusEntity status = new HelmetStatusEntity();
        status.setWorkerId(worker.getWorkerId());
        status.setWorkerName(worker.getName());
        status.setHelmetWorn(req.helmet_worn() == null || req.helmet_worn());
        status.setRecordedAt(parseTime(req.timestamp()));

        HelmetStatusEntity saved = helmetStatusRepository.save(status);
        alertEvaluationService.evaluateHelmet(saved, worker.getAssignedZone());
        messagingTemplate.convertAndSend("/topic/workers/" + worker.getWorkerId(), saved);
        return saved;
    }

    @Transactional
    public EnvironmentReadingEntity ingestEnvironment(EnvironmentRequest req) {
        String zoneId = nonBlank(req.zone_id(), "zone-c").toLowerCase();
        EnvironmentReadingEntity env = new EnvironmentReadingEntity();
        env.setZoneId(zoneId);
        env.setMq2(req.mq2() != null ? req.mq2() : 0.0);
        env.setMq4(req.mq4() != null ? req.mq4() : 0.0);
        env.setMq7(req.mq7() != null ? req.mq7() : 0.0);
        env.setMq9(req.mq9() != null ? req.mq9() : 0.0);
        env.setMq135(req.mq135() != null ? req.mq135() : 0.0);
        env.setTemperature(req.temperature() != null ? req.temperature() : 25.0);
        env.setFlameDetected(Boolean.TRUE.equals(req.flame_detected()));
        env.setRecordedAt(parseTime(req.timestamp()));

        EnvironmentReadingEntity saved = environmentReadingRepository.save(env);
        alertEvaluationService.evaluateEnvironment(saved);
        messagingTemplate.convertAndSend("/topic/zones/" + zoneId, saved);
        return saved;
    }

    @Transactional
    public AlertEntity triggerSos(String workerId, String zoneOverride, String clientEventId) {
        WorkerEntity worker = workerRepository.findByWorkerIdIgnoreCase(workerId)
            .orElseGet(() -> ensureWorker(workerId, workerId));
        String zone = nonBlank(zoneOverride, worker.getAssignedZone());

        WearableReadingEntity sosReading = new WearableReadingEntity();
        sosReading.setWorkerId(worker.getWorkerId());
        sosReading.setWorkerName(worker.getName());
        sosReading.setHeartRate(128);
        sosReading.setSpo2(95);
        sosReading.setSosTriggered(true);
        sosReading.setRecordedAt(Instant.now());
        wearableReadingRepository.save(sosReading);

        return alertEvaluationService.createAndBroadcast(
            worker.getWorkerId(),
            worker.getName(),
            zone,
            "sos",
            "critical",
            "EMERGENCY SOS BROADCAST: " + worker.getName().toUpperCase() + " triggered distress beacon in " + zone.toUpperCase() + "!",
            Instant.now(),
            clientEventId
        );
    }

    @Transactional
    public int resolveCriticalAlerts(String resolvedBy, String workerId) {
        List<AlertEntity> critical = alertRepository.findBySeverityAndResolvedFalse("critical");
        int count = 0;
        Instant now = Instant.now();
        for (AlertEntity alert : critical) {
            if (workerId == null || workerId.isBlank() || workerId.equalsIgnoreCase(alert.getWorkerId())) {
                alert.setResolved(true);
                alert.setResolvedBy(resolvedBy);
                alert.setResolvedAt(now);
                alert.setResolutionNote("Emergency resolved by " + resolvedBy);
                AlertEntity saved = alertRepository.save(alert);
                alertEvaluationService.broadcastAlert(saved);
                count++;
            }
        }
        return count;
    }

    private boolean markAttendance(WorkerEntity worker, PpeEntryLogEntity scan) {
        LocalDate date = LocalDate.ofInstant(scan.getScannedAt(), ZoneOffset.UTC);
        var existing = attendanceRepository.findByWorkerIdAndAttendanceDateAndShift(worker.getWorkerId(), date, worker.getShift());
        if (existing.isPresent()) return false;

        AttendanceRecordEntity rec = new AttendanceRecordEntity();
        rec.setWorkerId(worker.getWorkerId());
        rec.setAttendanceDate(date);
        rec.setShift(worker.getShift());
        rec.setStatus("PRESENT");
        rec.setEntryTime(scan.getScannedAt());
        rec.setGateId(scan.getGateId());
        rec.setGpsLat(scan.getGpsLat());
        rec.setGpsLng(scan.getGpsLng());
        rec.setGeoLocation(scan.getGeoLocation());
        rec.setPpeLogId(scan.getId());
        attendanceRepository.save(rec);
        return true;
    }

    private WorkerEntity ensureWorker(String workerId, String workerName) {
        return workerRepository.findByWorkerIdIgnoreCase(workerId).orElseGet(() -> {
            WorkerEntity w = new WorkerEntity();
            w.setWorkerId(workerId);
            w.setName(workerName);
            w.setRfidTag("RFID-" + workerId);
            w.setShift("Shift A (06:00 - 14:00)");
            w.setAssignedZone("zone-c");
            w.setStatus("active");
            return workerRepository.save(w);
        });
    }

    private static Instant parseTime(String iso) {
        if (iso == null || iso.isBlank()) return Instant.now();
        try {
            return Instant.parse(iso.trim());
        } catch (Exception e) {
            return Instant.now();
        }
    }

    private static String nonBlank(String primary, String fallback) {
        if (primary != null && !primary.isBlank()) return primary.trim();
        return fallback;
    }
}
