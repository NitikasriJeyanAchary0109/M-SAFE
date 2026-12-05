-- ==============================================================================
-- M-SAFE v2 (SIH 25182) — FLYWAY V1 CORE RELATIONAL SCHEMA
-- Compatible with Supabase Managed PostgreSQL and H2 (MODE=PostgreSQL)
-- ==============================================================================

CREATE TABLE IF NOT EXISTS workers (
    worker_id          VARCHAR(32) PRIMARY KEY,
    name               VARCHAR(160) NOT NULL,
    rfid_tag           VARCHAR(64) NOT NULL UNIQUE,
    shift              VARCHAR(64) NOT NULL,
    assigned_zone      VARCHAR(16) NOT NULL,
    contact_number     VARCHAR(32),
    photo_url          VARCHAR(512),
    helmet_device_id   VARCHAR(64),
    wearable_device_id VARCHAR(64),
    status             VARCHAR(16) NOT NULL DEFAULT 'active',
    dob                VARCHAR(32),
    blood_group        VARCHAR(16),
    address            VARCHAR(512),
    working_area       VARCHAR(128),
    designation        VARCHAR(128),
    created_at         TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at         TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS user_roles (
    id                 UUID PRIMARY KEY,
    staff_id           VARCHAR(32) UNIQUE,
    email              VARCHAR(160) NOT NULL UNIQUE,
    name               VARCHAR(160) NOT NULL,
    role               VARCHAR(32) NOT NULL,
    assigned_zone      VARCHAR(16),
    worker_id          VARCHAR(32),
    shift              VARCHAR(64),
    phone              VARCHAR(32),
    dob                VARCHAR(32),
    blood_group        VARCHAR(16),
    address            VARCHAR(512),
    working_area       VARCHAR(128),
    designation        VARCHAR(128),
    created_at         TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at         TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_user_roles_worker FOREIGN KEY (worker_id) REFERENCES workers(worker_id) ON DELETE SET NULL
);

CREATE TABLE IF NOT EXISTS ppe_entry_logs (
    id                 UUID PRIMARY KEY,
    external_scan_id   VARCHAR(64) UNIQUE,
    worker_id          VARCHAR(32) NOT NULL,
    worker_name        VARCHAR(160) NOT NULL,
    helmet             BOOLEAN NOT NULL DEFAULT FALSE,
    vest               BOOLEAN NOT NULL DEFAULT FALSE,
    gloves             BOOLEAN NOT NULL DEFAULT FALSE,
    boots              BOOLEAN NOT NULL DEFAULT FALSE,
    cap_lamp           BOOLEAN NOT NULL DEFAULT TRUE,
    gas_detector       BOOLEAN NOT NULL DEFAULT TRUE,
    self_rescuer       BOOLEAN NOT NULL DEFAULT TRUE,
    compliant          BOOLEAN NOT NULL DEFAULT FALSE,
    access_granted     BOOLEAN NOT NULL DEFAULT FALSE,
    face_confidence    DOUBLE PRECISION,
    gate_id            VARCHAR(64),
    gps_lat            DOUBLE PRECISION,
    gps_lng            DOUBLE PRECISION,
    geo_location       VARCHAR(256),
    incident_reason    VARCHAR(512),
    offline_synced     BOOLEAN NOT NULL DEFAULT FALSE,
    scanned_at         TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_ppe_worker FOREIGN KEY (worker_id) REFERENCES workers(worker_id) ON DELETE CASCADE
);

CREATE TABLE IF NOT EXISTS attendance_records (
    id                 UUID PRIMARY KEY,
    worker_id          VARCHAR(32) NOT NULL,
    attendance_date    DATE NOT NULL,
    shift              VARCHAR(64) NOT NULL,
    status             VARCHAR(24) NOT NULL DEFAULT 'PRESENT',
    entry_time         TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT CURRENT_TIMESTAMP,
    gate_id            VARCHAR(64),
    gps_lat            DOUBLE PRECISION,
    gps_lng            DOUBLE PRECISION,
    geo_location       VARCHAR(256),
    ppe_log_id         UUID,
    CONSTRAINT fk_attendance_worker FOREIGN KEY (worker_id) REFERENCES workers(worker_id) ON DELETE CASCADE,
    CONSTRAINT uq_attendance_worker_day_shift UNIQUE (worker_id, attendance_date, shift)
);

CREATE TABLE IF NOT EXISTS helmet_status (
    id                 UUID PRIMARY KEY,
    worker_id          VARCHAR(32) NOT NULL,
    worker_name        VARCHAR(160) NOT NULL,
    helmet_worn        BOOLEAN NOT NULL DEFAULT TRUE,
    recorded_at        TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_helmet_worker FOREIGN KEY (worker_id) REFERENCES workers(worker_id) ON DELETE CASCADE
);

CREATE TABLE IF NOT EXISTS wearable_readings (
    id                 UUID PRIMARY KEY,
    external_event_id  VARCHAR(64) UNIQUE,
    worker_id          VARCHAR(32) NOT NULL,
    worker_name        VARCHAR(160) NOT NULL,
    heart_rate         INTEGER NOT NULL,
    spo2               INTEGER NOT NULL DEFAULT 98,
    accel_x            DOUBLE PRECISION NOT NULL DEFAULT 0.0,
    accel_y            DOUBLE PRECISION NOT NULL DEFAULT 0.0,
    accel_z            DOUBLE PRECISION NOT NULL DEFAULT 1.0,
    fall_detected      BOOLEAN NOT NULL DEFAULT FALSE,
    sos_triggered      BOOLEAN NOT NULL DEFAULT FALSE,
    recorded_at        TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_wearable_worker FOREIGN KEY (worker_id) REFERENCES workers(worker_id) ON DELETE CASCADE
);

CREATE TABLE IF NOT EXISTS environment_readings (
    id                 UUID PRIMARY KEY,
    zone_id            VARCHAR(16) NOT NULL,
    mq2                DOUBLE PRECISION NOT NULL,
    mq4                DOUBLE PRECISION NOT NULL,
    mq7                DOUBLE PRECISION NOT NULL,
    mq9                DOUBLE PRECISION NOT NULL,
    mq135              DOUBLE PRECISION NOT NULL,
    temperature        DOUBLE PRECISION NOT NULL,
    flame_detected     BOOLEAN NOT NULL DEFAULT FALSE,
    recorded_at        TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS alerts (
    id                 UUID PRIMARY KEY,
    client_event_id    VARCHAR(64) UNIQUE,
    worker_id          VARCHAR(32),
    worker_name        VARCHAR(160),
    zone_id            VARCHAR(16),
    type               VARCHAR(24) NOT NULL,
    severity           VARCHAR(16) NOT NULL,
    message            VARCHAR(1000) NOT NULL,
    resolved           BOOLEAN NOT NULL DEFAULT FALSE,
    resolved_by        VARCHAR(64),
    resolved_at        TIMESTAMP WITH TIME ZONE,
    resolution_note    VARCHAR(512),
    created_at         TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_alert_worker FOREIGN KEY (worker_id) REFERENCES workers(worker_id) ON DELETE SET NULL
);

CREATE TABLE IF NOT EXISTS supervisor_notifications (
    id                 UUID PRIMARY KEY,
    client_event_id    VARCHAR(64) UNIQUE,
    worker_id          VARCHAR(32) NOT NULL,
    worker_name        VARCHAR(160) NOT NULL,
    type               VARCHAR(32) NOT NULL,
    title              VARCHAR(200) NOT NULL,
    message            VARCHAR(1000) NOT NULL,
    issued_by          VARCHAR(160) NOT NULL,
    status             VARCHAR(24) NOT NULL DEFAULT 'DELIVERED',
    created_at         TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT CURRENT_TIMESTAMP,
    acknowledged_at    TIMESTAMP WITH TIME ZONE,
    CONSTRAINT fk_notif_worker FOREIGN KEY (worker_id) REFERENCES workers(worker_id) ON DELETE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_workers_zone ON workers(assigned_zone);
CREATE INDEX IF NOT EXISTS idx_user_roles_role ON user_roles(role);
CREATE INDEX IF NOT EXISTS idx_ppe_worker_ts ON ppe_entry_logs(worker_id, scanned_at DESC);
CREATE INDEX IF NOT EXISTS idx_ppe_ts ON ppe_entry_logs(scanned_at DESC);
CREATE INDEX IF NOT EXISTS idx_attendance_worker_date ON attendance_records(worker_id, attendance_date DESC);
CREATE INDEX IF NOT EXISTS idx_wearables_worker_ts ON wearable_readings(worker_id, recorded_at DESC);
CREATE INDEX IF NOT EXISTS idx_helmet_worker_ts ON helmet_status(worker_id, recorded_at DESC);
CREATE INDEX IF NOT EXISTS idx_env_zone_ts ON environment_readings(zone_id, recorded_at DESC);
CREATE INDEX IF NOT EXISTS idx_alerts_severity_resolved ON alerts(severity, resolved, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_notif_worker_ts ON supervisor_notifications(worker_id, created_at DESC);
