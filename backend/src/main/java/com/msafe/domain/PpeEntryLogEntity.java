package com.msafe.domain;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.PrePersist;
import jakarta.persistence.Table;
import java.time.Instant;
import java.util.ArrayList;
import java.util.List;
import java.util.UUID;

@Entity
@Table(name = "ppe_entry_logs")
public class PpeEntryLogEntity {

    @Id
    @Column(name = "id", nullable = false)
    private UUID id;

    @Column(name = "external_scan_id", length = 64, unique = true)
    private String externalScanId;

    @Column(name = "worker_id", length = 32, nullable = false)
    private String workerId;

    @Column(name = "worker_name", length = 160, nullable = false)
    private String workerName;

    @Column(name = "helmet", nullable = false)
    private boolean helmet;

    @Column(name = "vest", nullable = false)
    private boolean vest;

    @Column(name = "gloves", nullable = false)
    private boolean gloves;

    @Column(name = "boots", nullable = false)
    private boolean boots;

    @Column(name = "cap_lamp", nullable = false)
    private boolean capLamp = true;

    @Column(name = "gas_detector", nullable = false)
    private boolean gasDetector = true;

    @Column(name = "self_rescuer", nullable = false)
    private boolean selfRescuer = true;

    @Column(name = "compliant", nullable = false)
    private boolean compliant;

    @Column(name = "access_granted", nullable = false)
    private boolean accessGranted;

    @Column(name = "face_confidence")
    private Double faceConfidence;

    @Column(name = "gate_id", length = 64)
    private String gateId;

    @Column(name = "gps_lat")
    private Double gpsLat;

    @Column(name = "gps_lng")
    private Double gpsLng;

    @Column(name = "geo_location", length = 256)
    private String geoLocation;

    @Column(name = "incident_reason", length = 512)
    private String incidentReason;

    @Column(name = "offline_synced", nullable = false)
    private boolean offlineSynced;

    @Column(name = "scanned_at", nullable = false)
    private Instant scannedAt;

    @PrePersist
    void onCreate() {
        if (id == null) id = UUID.randomUUID();
        if (scannedAt == null) scannedAt = Instant.now();
    }

    public List<String> missingItems() {
        List<String> missing = new ArrayList<>();
        if (!helmet) missing.add("Helmet");
        if (!vest) missing.add("Vest");
        if (!gloves) missing.add("Gloves");
        if (!boots) missing.add("Boots");
        if (!capLamp) missing.add("Cap Lamp");
        if (!gasDetector) missing.add("Gas Detector");
        if (!selfRescuer) missing.add("Self-Rescuer");
        return missing;
    }

    public UUID getId() { return id; }
    public void setId(UUID id) { this.id = id; }
    public String getExternalScanId() { return externalScanId; }
    public void setExternalScanId(String externalScanId) { this.externalScanId = externalScanId; }
    public String getWorkerId() { return workerId; }
    public void setWorkerId(String workerId) { this.workerId = workerId; }
    public String getWorkerName() { return workerName; }
    public void setWorkerName(String workerName) { this.workerName = workerName; }
    public boolean isHelmet() { return helmet; }
    public void setHelmet(boolean helmet) { this.helmet = helmet; }
    public boolean isVest() { return vest; }
    public void setVest(boolean vest) { this.vest = vest; }
    public boolean isGloves() { return gloves; }
    public void setGloves(boolean gloves) { this.gloves = gloves; }
    public boolean isBoots() { return boots; }
    public void setBoots(boolean boots) { this.boots = boots; }
    public boolean isCapLamp() { return capLamp; }
    public void setCapLamp(boolean capLamp) { this.capLamp = capLamp; }
    public boolean isGasDetector() { return gasDetector; }
    public void setGasDetector(boolean gasDetector) { this.gasDetector = gasDetector; }
    public boolean isSelfRescuer() { return selfRescuer; }
    public void setSelfRescuer(boolean selfRescuer) { this.selfRescuer = selfRescuer; }
    public boolean isCompliant() { return compliant; }
    public void setCompliant(boolean compliant) { this.compliant = compliant; }
    public boolean isAccessGranted() { return accessGranted; }
    public void setAccessGranted(boolean accessGranted) { this.accessGranted = accessGranted; }
    public Double getFaceConfidence() { return faceConfidence; }
    public void setFaceConfidence(Double faceConfidence) { this.faceConfidence = faceConfidence; }
    public String getGateId() { return gateId; }
    public void setGateId(String gateId) { this.gateId = gateId; }
    public Double getGpsLat() { return gpsLat; }
    public void setGpsLat(Double gpsLat) { this.gpsLat = gpsLat; }
    public Double getGpsLng() { return gpsLng; }
    public void setGpsLng(Double gpsLng) { this.gpsLng = gpsLng; }
    public String getGeoLocation() { return geoLocation; }
    public void setGeoLocation(String geoLocation) { this.geoLocation = geoLocation; }
    public String getIncidentReason() { return incidentReason; }
    public void setIncidentReason(String incidentReason) { this.incidentReason = incidentReason; }
    public boolean isOfflineSynced() { return offlineSynced; }
    public void setOfflineSynced(boolean offlineSynced) { this.offlineSynced = offlineSynced; }
    public Instant getScannedAt() { return scannedAt; }
    public void setScannedAt(Instant scannedAt) { this.scannedAt = scannedAt; }
}
