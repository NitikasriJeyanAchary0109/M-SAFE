package com.msafe.domain;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.PrePersist;
import jakarta.persistence.Table;
import java.time.Instant;
import java.util.UUID;

@Entity
@Table(name = "helmet_status")
public class HelmetStatusEntity {

    @Id
    @Column(name = "id", nullable = false)
    private UUID id;

    @Column(name = "worker_id", length = 32, nullable = false)
    private String workerId;

    @Column(name = "worker_name", length = 160, nullable = false)
    private String workerName;

    @Column(name = "helmet_worn", nullable = false)
    private boolean helmetWorn = true;

    @Column(name = "recorded_at", nullable = false)
    private Instant recordedAt;

    @PrePersist
    void onCreate() {
        if (id == null) id = UUID.randomUUID();
        if (recordedAt == null) recordedAt = Instant.now();
    }

    public UUID getId() { return id; }
    public void setId(UUID id) { this.id = id; }
    public String getWorkerId() { return workerId; }
    public void setWorkerId(String workerId) { this.workerId = workerId; }
    public String getWorkerName() { return workerName; }
    public void setWorkerName(String workerName) { this.workerName = workerName; }
    public boolean isHelmetWorn() { return helmetWorn; }
    public void setHelmetWorn(boolean helmetWorn) { this.helmetWorn = helmetWorn; }
    public Instant getRecordedAt() { return recordedAt; }
    public void setRecordedAt(Instant recordedAt) { this.recordedAt = recordedAt; }
}
