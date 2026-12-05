package com.msafe.domain;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.PrePersist;
import jakarta.persistence.Table;
import java.time.Instant;
import java.util.UUID;

@Entity
@Table(name = "environment_readings")
public class EnvironmentReadingEntity {

    @Id
    @Column(name = "id", nullable = false)
    private UUID id;

    @Column(name = "zone_id", length = 16, nullable = false)
    private String zoneId;

    @Column(name = "mq2", nullable = false)
    private double mq2;

    @Column(name = "mq4", nullable = false)
    private double mq4;

    @Column(name = "mq7", nullable = false)
    private double mq7;

    @Column(name = "mq9", nullable = false)
    private double mq9;

    @Column(name = "mq135", nullable = false)
    private double mq135;

    @Column(name = "temperature", nullable = false)
    private double temperature;

    @Column(name = "flame_detected", nullable = false)
    private boolean flameDetected;

    @Column(name = "recorded_at", nullable = false)
    private Instant recordedAt;

    @PrePersist
    void onCreate() {
        if (id == null) id = UUID.randomUUID();
        if (recordedAt == null) recordedAt = Instant.now();
    }

    public UUID getId() { return id; }
    public void setId(UUID id) { this.id = id; }
    public String getZoneId() { return zoneId; }
    public void setZoneId(String zoneId) { this.zoneId = zoneId; }
    public double getMq2() { return mq2; }
    public void setMq2(double mq2) { this.mq2 = mq2; }
    public double getMq4() { return mq4; }
    public void setMq4(double mq4) { this.mq4 = mq4; }
    public double getMq7() { return mq7; }
    public void setMq7(double mq7) { this.mq7 = mq7; }
    public double getMq9() { return mq9; }
    public void setMq9(double mq9) { this.mq9 = mq9; }
    public double getMq135() { return mq135; }
    public void setMq135(double mq135) { this.mq135 = mq135; }
    public double getTemperature() { return temperature; }
    public void setTemperature(double temperature) { this.temperature = temperature; }
    public boolean isFlameDetected() { return flameDetected; }
    public void setFlameDetected(boolean flameDetected) { this.flameDetected = flameDetected; }
    public Instant getRecordedAt() { return recordedAt; }
    public void setRecordedAt(Instant recordedAt) { this.recordedAt = recordedAt; }
}
