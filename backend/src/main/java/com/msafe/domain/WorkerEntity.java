package com.msafe.domain;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.PrePersist;
import jakarta.persistence.PreUpdate;
import jakarta.persistence.Table;
import java.time.Instant;

@Entity
@Table(name = "workers")
public class WorkerEntity {

    @Id
    @Column(name = "worker_id", length = 32, nullable = false)
    private String workerId;

    @Column(name = "name", length = 160, nullable = false)
    private String name;

    @Column(name = "rfid_tag", length = 64, nullable = false, unique = true)
    private String rfidTag;

    @Column(name = "shift", length = 64, nullable = false)
    private String shift;

    @Column(name = "assigned_zone", length = 16, nullable = false)
    private String assignedZone;

    @Column(name = "contact_number", length = 32)
    private String contactNumber;

    @Column(name = "photo_url", length = 512)
    private String photoUrl;

    @Column(name = "helmet_device_id", length = 64)
    private String helmetDeviceId;

    @Column(name = "wearable_device_id", length = 64)
    private String wearableDeviceId;

    @Column(name = "status", length = 16, nullable = false)
    private String status = "active";

    @Column(name = "dob", length = 32)
    private String dob;

    @Column(name = "blood_group", length = 16)
    private String bloodGroup;

    @Column(name = "address", length = 512)
    private String address;

    @Column(name = "working_area", length = 128)
    private String workingArea;

    @Column(name = "designation", length = 128)
    private String designation;

    @Column(name = "created_at", nullable = false)
    private Instant createdAt;

    @Column(name = "updated_at", nullable = false)
    private Instant updatedAt;

    @PrePersist
    void onCreate() {
        Instant now = Instant.now();
        if (createdAt == null) createdAt = now;
        if (updatedAt == null) updatedAt = now;
        if (status == null || status.isBlank()) status = "active";
    }

    @PreUpdate
    void onUpdate() {
        updatedAt = Instant.now();
    }

    public String getWorkerId() { return workerId; }
    public void setWorkerId(String workerId) { this.workerId = workerId; }
    public String getName() { return name; }
    public void setName(String name) { this.name = name; }
    public String getRfidTag() { return rfidTag; }
    public void setRfidTag(String rfidTag) { this.rfidTag = rfidTag; }
    public String getShift() { return shift; }
    public void setShift(String shift) { this.shift = shift; }
    public String getAssignedZone() { return assignedZone; }
    public void setAssignedZone(String assignedZone) { this.assignedZone = assignedZone; }
    public String getContactNumber() { return contactNumber; }
    public void setContactNumber(String contactNumber) { this.contactNumber = contactNumber; }
    public String getPhotoUrl() { return photoUrl; }
    public void setPhotoUrl(String photoUrl) { this.photoUrl = photoUrl; }
    public String getHelmetDeviceId() { return helmetDeviceId; }
    public void setHelmetDeviceId(String helmetDeviceId) { this.helmetDeviceId = helmetDeviceId; }
    public String getWearableDeviceId() { return wearableDeviceId; }
    public void setWearableDeviceId(String wearableDeviceId) { this.wearableDeviceId = wearableDeviceId; }
    public String getStatus() { return status; }
    public void setStatus(String status) { this.status = status; }
    public String getDob() { return dob; }
    public void setDob(String dob) { this.dob = dob; }
    public String getBloodGroup() { return bloodGroup; }
    public void setBloodGroup(String bloodGroup) { this.bloodGroup = bloodGroup; }
    public String getAddress() { return address; }
    public void setAddress(String address) { this.address = address; }
    public String getWorkingArea() { return workingArea; }
    public void setWorkingArea(String workingArea) { this.workingArea = workingArea; }
    public String getDesignation() { return designation; }
    public void setDesignation(String designation) { this.designation = designation; }
    public Instant getCreatedAt() { return createdAt; }
    public void setCreatedAt(Instant createdAt) { this.createdAt = createdAt; }
    public Instant getUpdatedAt() { return updatedAt; }
    public void setUpdatedAt(Instant updatedAt) { this.updatedAt = updatedAt; }
}
