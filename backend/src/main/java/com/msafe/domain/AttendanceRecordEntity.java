package com.msafe.domain;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.PrePersist;
import jakarta.persistence.Table;
import java.time.Instant;
import java.time.LocalDate;
import java.util.UUID;

@Entity
@Table(name = "attendance_records")
public class AttendanceRecordEntity {

    @Id
    @Column(name = "id", nullable = false)
    private UUID id;

    @Column(name = "worker_id", length = 32, nullable = false)
    private String workerId;

    @Column(name = "attendance_date", nullable = false)
    private LocalDate attendanceDate;

    @Column(name = "shift", length = 64, nullable = false)
    private String shift;

    @Column(name = "status", length = 24, nullable = false)
    private String status = "PRESENT";

    @Column(name = "entry_time", nullable = false)
    private Instant entryTime;

    @Column(name = "gate_id", length = 64)
    private String gateId;

    @Column(name = "gps_lat")
    private Double gpsLat;

    @Column(name = "gps_lng")
    private Double gpsLng;

    @Column(name = "geo_location", length = 256)
    private String geoLocation;

    @Column(name = "ppe_log_id")
    private UUID ppeLogId;

    @PrePersist
    void onCreate() {
        if (id == null) id = UUID.randomUUID();
        if (entryTime == null) entryTime = Instant.now();
        if (status == null || status.isBlank()) status = "PRESENT";
    }

    public UUID getId() { return id; }
    public void setId(UUID id) { this.id = id; }
    public String getWorkerId() { return workerId; }
    public void setWorkerId(String workerId) { this.workerId = workerId; }
    public LocalDate getAttendanceDate() { return attendanceDate; }
    public void setAttendanceDate(LocalDate attendanceDate) { this.attendanceDate = attendanceDate; }
    public String getShift() { return shift; }
    public void setShift(String shift) { this.shift = shift; }
    public String getStatus() { return status; }
    public void setStatus(String status) { this.status = status; }
    public Instant getEntryTime() { return entryTime; }
    public void setEntryTime(Instant entryTime) { this.entryTime = entryTime; }
    public String getGateId() { return gateId; }
    public void setGateId(String gateId) { this.gateId = gateId; }
    public Double getGpsLat() { return gpsLat; }
    public void setGpsLat(Double gpsLat) { this.gpsLat = gpsLat; }
    public Double getGpsLng() { return gpsLng; }
    public void setGpsLng(Double gpsLng) { this.gpsLng = gpsLng; }
    public String getGeoLocation() { return geoLocation; }
    public void setGeoLocation(String geoLocation) { this.geoLocation = geoLocation; }
    public UUID getPpeLogId() { return ppeLogId; }
    public void setPpeLogId(UUID ppeLogId) { this.ppeLogId = ppeLogId; }
}
