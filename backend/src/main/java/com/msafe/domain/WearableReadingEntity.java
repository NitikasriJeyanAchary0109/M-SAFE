package com.msafe.domain;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.PrePersist;
import jakarta.persistence.Table;
import java.time.Instant;
import java.util.UUID;

@Entity
@Table(name = "wearable_readings")
public class WearableReadingEntity {

    @Id
    @Column(name = "id", nullable = false)
    private UUID id;

    @Column(name = "external_event_id", length = 64, unique = true)
    private String externalEventId;

    @Column(name = "worker_id", length = 32, nullable = false)
    private String workerId;

    @Column(name = "worker_name", length = 160, nullable = false)
    private String workerName;

    @Column(name = "heart_rate", nullable = false)
    private int heartRate;

    @Column(name = "spo2", nullable = false)
    private int spo2 = 98;

    @Column(name = "accel_x", nullable = false)
    private double accelX;

    @Column(name = "accel_y", nullable = false)
    private double accelY;

    @Column(name = "accel_z", nullable = false)
    private double accelZ = 1.0;

    @Column(name = "fall_detected", nullable = false)
    private boolean fallDetected;

    @Column(name = "sos_triggered", nullable = false)
    private boolean sosTriggered;

    @Column(name = "recorded_at", nullable = false)
    private Instant recordedAt;

    @PrePersist
    void onCreate() {
        if (id == null) id = UUID.randomUUID();
        if (recordedAt == null) recordedAt = Instant.now();
    }

    public UUID getId() { return id; }
    public void setId(UUID id) { this.id = id; }
    public String getExternalEventId() { return externalEventId; }
    public void setExternalEventId(String externalEventId) { this.externalEventId = externalEventId; }
    public String getWorkerId() { return workerId; }
    public void setWorkerId(String workerId) { this.workerId = workerId; }
    public String getWorkerName() { return workerName; }
    public void setWorkerName(String workerName) { this.workerName = workerName; }
    public int getHeartRate() { return heartRate; }
    public void setHeartRate(int heartRate) { this.heartRate = heartRate; }
    public int getSpo2() { return spo2; }
    public void setSpo2(int spo2) { this.spo2 = spo2; }
    public double getAccelX() { return accelX; }
    public void setAccelX(double accelX) { this.accelX = accelX; }
    public double getAccelY() { return accelY; }
    public void setAccelY(double accelY) { this.accelY = accelY; }
    public double getAccelZ() { return accelZ; }
    public void setAccelZ(double accelZ) { this.accelZ = accelZ; }
    public boolean isFallDetected() { return fallDetected; }
    public void setFallDetected(boolean fallDetected) { this.fallDetected = fallDetected; }
    public boolean isSosTriggered() { return sosTriggered; }
    public void setSosTriggered(boolean sosTriggered) { this.sosTriggered = sosTriggered; }
    public Instant getRecordedAt() { return recordedAt; }
    public void setRecordedAt(Instant recordedAt) { this.recordedAt = recordedAt; }
}
