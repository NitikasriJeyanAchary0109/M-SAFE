package com.msafe.ingestion;

import com.msafe.domain.AlertEntity;
import com.msafe.domain.EnvironmentReadingEntity;
import com.msafe.domain.HelmetStatusEntity;
import com.msafe.domain.PpeEntryLogEntity;
import com.msafe.domain.WearableReadingEntity;
import com.msafe.domain.repo.AlertRepository;
import com.msafe.domain.repo.PpeEntryLogRepository;
import com.msafe.notifications.NotificationService;
import java.time.Instant;
import java.util.List;
import org.springframework.messaging.simp.SimpMessagingTemplate;
import org.springframework.stereotype.Service;

@Service
public class AlertEvaluationService {

    private final AlertRepository alertRepository;
    private final PpeEntryLogRepository ppeEntryLogRepository;
    private final SimpMessagingTemplate messagingTemplate;
    private final NotificationService notificationService;

    public AlertEvaluationService(
        AlertRepository alertRepository,
        PpeEntryLogRepository ppeEntryLogRepository,
        SimpMessagingTemplate messagingTemplate,
        NotificationService notificationService
    ) {
        this.alertRepository = alertRepository;
        this.ppeEntryLogRepository = ppeEntryLogRepository;
        this.messagingTemplate = messagingTemplate;
        this.notificationService = notificationService;
    }

    public AlertEntity createAndBroadcast(
        String workerId,
        String workerName,
        String zoneId,
        String type,
        String severity,
        String message,
        Instant timestamp,
        String clientEventId
    ) {
        if (clientEventId != null && !clientEventId.isBlank()) {
            var existing = alertRepository.findByClientEventId(clientEventId);
            if (existing.isPresent()) return existing.get();
        }

        AlertEntity alert = new AlertEntity();
        alert.setClientEventId(clientEventId);
        alert.setWorkerId(workerId);
        alert.setWorkerName(workerName);
        alert.setZoneId(zoneId);
        alert.setType(type);
        alert.setSeverity(severity);
        alert.setMessage(message);
        alert.setResolved(false);
        alert.setCreatedAt(timestamp != null ? timestamp : Instant.now());

        AlertEntity saved = alertRepository.save(alert);
        broadcastAlert(saved);
        notificationService.dispatchAlertNotification(saved);
        return saved;
    }

    public void broadcastAlert(AlertEntity alert) {
        messagingTemplate.convertAndSend("/topic/alerts", alert);
        if (alert.getWorkerId() != null && !alert.getWorkerId().isBlank()) {
            messagingTemplate.convertAndSend("/topic/workers/" + alert.getWorkerId(), alert);
        }
    }

    public void evaluatePpeEntry(PpeEntryLogEntity log, String zoneId) {
        if (log.isCompliant()) return;
        List<String> missing = log.missingItems();
        long priorViolations = ppeEntryLogRepository.findByWorkerIdOrderByScannedAtDesc(log.getWorkerId())
            .stream()
            .filter(entry -> !entry.isCompliant() && !entry.getId().equals(log.getId()))
            .count();

        boolean repeatOffender = priorViolations >= 1;
        String severity = repeatOffender ? "critical" : "warning";
        String prefix = repeatOffender ? "REPEAT PPE VIOLATION" : "ENTRY GATE FLAG";
        String msg = String.format(
            "%s: %s (%s) denied entry at %s — missing %s.",
            prefix,
            log.getWorkerName(),
            log.getWorkerId(),
            log.getGateId() != null ? log.getGateId() : "Turnstile",
            missing.isEmpty() ? "mandatory PPE" : String.join(", ", missing)
        );

        createAndBroadcast(log.getWorkerId(), log.getWorkerName(), zoneId, "ppe", severity, msg, log.getScannedAt(), null);
    }

    public void evaluateHelmet(HelmetStatusEntity helmet, String zoneId) {
        if (helmet.isHelmetWorn()) return;
        String msg = String.format(
            "PPE VIOLATION: Mining helmet removed by %s (%s) while underground.",
            helmet.getWorkerName(),
            helmet.getWorkerId()
        );
        createAndBroadcast(helmet.getWorkerId(), helmet.getWorkerName(), zoneId, "ppe", "warning", msg, helmet.getRecordedAt(), null);
    }

    public void evaluateWearable(WearableReadingEntity w, String zoneId) {
        if (w.isFallDetected()) {
            createAndBroadcast(
                w.getWorkerId(), w.getWorkerName(), zoneId, "fall", "critical",
                String.format("EMERGENCY: FALL / IMPACT DETECTED for %s (%s). IMU deceleration trigger.", w.getWorkerName(), w.getWorkerId()),
                w.getRecordedAt(), null
            );
        }
        if (w.isSosTriggered()) {
            createAndBroadcast(
                w.getWorkerId(), w.getWorkerName(), zoneId, "sos", "critical",
                String.format("EMERGENCY SOS BROADCAST: %s (%s) activated wearable distress beacon.", w.getWorkerName(), w.getWorkerId()),
                w.getRecordedAt(), null
            );
        }
        if (w.getSpo2() > 0 && w.getSpo2() < 90) {
            createAndBroadcast(
                w.getWorkerId(), w.getWorkerName(), zoneId, "health", "critical",
                String.format("CRITICAL HYPOXIA: %s (%s) blood oxygen dropped to %d%%.", w.getWorkerName(), w.getWorkerId(), w.getSpo2()),
                w.getRecordedAt(), null
            );
        }
        if (w.getHeartRate() > 140) {
            createAndBroadcast(
                w.getWorkerId(), w.getWorkerName(), zoneId, "health", "warning",
                String.format("ELEVATED HEART RATE: %s (%s) pulse sustained at %d BPM.", w.getWorkerName(), w.getWorkerId(), w.getHeartRate()),
                w.getRecordedAt(), null
            );
        } else if (w.getHeartRate() > 0 && w.getHeartRate() < 45) {
            createAndBroadcast(
                w.getWorkerId(), w.getWorkerName(), zoneId, "health", "warning",
                String.format("BRADYCARDIA ALERT: %s (%s) pulse dropped to %d BPM.", w.getWorkerName(), w.getWorkerId(), w.getHeartRate()),
                w.getRecordedAt(), null
            );
        }
    }

    public void evaluateEnvironment(EnvironmentReadingEntity env) {
        String zoneTag = env.getZoneId().toUpperCase();
        if (env.isFlameDetected()) {
            createAndBroadcast(null, null, env.getZoneId(), "gas", "critical",
                "ACTIVE FLAME / THERMAL EVENT DETECTED IN " + zoneTag + ". Suppression protocol triggered.", env.getRecordedAt(), null);
        }
        if (env.getMq4() > 380) {
            createAndBroadcast(null, null, env.getZoneId(), "gas", "critical",
                String.format("CRITICAL METHANE (CH4) IN %s (MQ4: %.1f ppm). Explosive threshold!", zoneTag, env.getMq4()), env.getRecordedAt(), null);
        } else if (env.getMq4() > 250) {
            createAndBroadcast(null, null, env.getZoneId(), "gas", "warning",
                String.format("ELEVATED METHANE IN %s (MQ4: %.1f ppm). Increase exhaust airflow.", zoneTag, env.getMq4()), env.getRecordedAt(), null);
        }
        if (env.getMq7() > 180) {
            createAndBroadcast(null, null, env.getZoneId(), "gas", "critical",
                String.format("TOXIC CO HAZARD IN %s (MQ7: %.1f ppm).", zoneTag, env.getMq7()), env.getRecordedAt(), null);
        }
        if (env.getMq2() > 450) {
            createAndBroadcast(null, null, env.getZoneId(), "gas", "warning",
                String.format("SMOKE / AEROSOL SPIKE IN %s (MQ2: %.1f ppm).", zoneTag, env.getMq2()), env.getRecordedAt(), null);
        }
        if (env.getTemperature() > 44) {
            createAndBroadcast(null, null, env.getZoneId(), "system", "warning",
                String.format("HIGH THERMAL LOAD IN %s (%.1f °C).", zoneTag, env.getTemperature()), env.getRecordedAt(), null);
        }
    }
}
