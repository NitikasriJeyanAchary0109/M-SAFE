-- ==============================================================================
-- M-SAFE v2 (SIH 25182) — FLYWAY V2 DEMO & SEED DATA
-- ==============================================================================

INSERT INTO workers (worker_id, name, rfid_tag, shift, assigned_zone, contact_number, helmet_device_id, wearable_device_id, status, dob, blood_group, address, working_area, designation)
VALUES
    ('W001', 'Deepika', 'RFID-W001-D1', 'Shift A (06:00 - 14:00)', 'zone-c', '+91 98765 40004', 'HLM-W001', 'ESP32-W001', 'active', '1995-05-18', 'B-', 'Miners Row 14, Jharia', 'Zone C', 'Drill Operator'),
    ('W002', 'Rajesh Kumar', 'RFID-W002-R2', 'Shift A (06:00 - 14:00)', 'zone-a', '+91 98765 40012', 'HLM-W002', 'ESP32-W002', 'active', '1988-09-10', 'O+', 'Sector 4 Quarters, Dhanbad', 'Zone A', 'Support Timberman'),
    ('W003', 'Sunita Murmu', 'RFID-W003-S3', 'Shift A (06:00 - 14:00)', 'zone-b', '+91 98765 40013', 'HLM-W003', 'ESP32-W003', 'active', '1992-01-24', 'A+', 'Colliery Block B, Jharia', 'Zone B', 'Conveyor Attendant'),
    ('W004', 'Amit Singh', 'RFID-W004-A4', 'Shift C (22:00 - 06:00)', 'zone-c', '+91 98765 40014', 'HLM-W004', 'ESP32-W004', 'active', '1990-12-03', 'AB+', 'North Pit Colony, Dhanbad', 'Zone C', 'Continuous Miner Crew'),
    ('W005', 'Vikram Oraon', 'RFID-W005-V5', 'Shift A (06:00 - 14:00)', 'zone-a', '+91 98765 40015', 'HLM-W005', 'ESP32-W005', 'active', '1987-04-14', 'O-', 'Bastacolla Line 2, Jharia', 'Zone A', 'Loco Driver'),
    ('W006', 'Manoj Mahato', 'RFID-W006-M6', 'Shift B (14:00 - 22:00)', 'zone-c', '+91 98765 40016', 'HLM-W006', 'ESP32-W006', 'active', '1991-08-29', 'B+', 'Kusunda Colliery Road, Dhanbad', 'Zone C', 'Shearer Mechanic'),
    ('W007', 'Anita Soren', 'RFID-W007-N7', 'Shift B (14:00 - 22:00)', 'zone-d', '+91 98765 40017', 'HLM-W007', 'ESP32-W007', 'active', '1994-06-11', 'A-', 'Ventilation Block 3, Jharia', 'Zone D', 'Ventilation Officer'),
    ('WM-8492', 'Vikram Nayak', 'RFID-9842-X1', 'Shift A (06:00 - 14:00)', 'zone-c', '+91 98765 40021', 'HLM-8492', 'ESP32-8492', 'active', '1989-02-17', 'O+', 'Miners Colony 8, Dhanbad', 'Zone C', 'Face Loader'),
    ('WM-6288', 'Sunil Marandi', 'RFID-6288-F4', 'Shift A (06:00 - 14:00)', 'zone-c', '+91 98765 40022', 'HLM-6288', 'ESP32-6288', 'active', '1993-10-08', 'B+', 'East Shaft Quarters, Jharia', 'Zone C', 'Shotfirer Assistant');

INSERT INTO user_roles (id, staff_id, email, name, role, assigned_zone, worker_id, shift, phone, dob, blood_group, address, working_area, designation)
VALUES
    ('11111111-1111-1111-1111-111111111101', 'MM001', 'manager@msafe.mine', 'Operations Director Rao', 'mine_manager', NULL, NULL, 'General (09:00 - 18:00)', '+91 98765 40001', '1974-03-12', 'O+', 'Colliery Officers Colony, Dhanbad', 'Surface Control Room', 'Mine Manager'),
    ('11111111-1111-1111-1111-111111111102', 'SO001', 'safety@msafe.mine', 'Chief Safety Inspector Roy', 'safety_officer', NULL, NULL, 'General (09:00 - 18:00)', '+91 98765 40002', '1982-07-21', 'B+', 'Safety Block Quarters, Dhanbad', 'All Zones', 'Safety Officer'),
    ('11111111-1111-1111-1111-111111111103', 'SI001', 'incharge@msafe.mine', 'Shift In-Charge Meena', 'shift_incharge', 'zone-c', NULL, 'Shift A (06:00 - 14:00)', '+91 98765 40003', '1985-11-02', 'A+', 'Mine Staff Colony, Dhanbad', 'Zone C', 'Shift In Charge'),
    ('11111111-1111-1111-1111-111111111104', 'W001', 'worker@msafe.mine', 'Deepika', 'mine_worker', 'zone-c', 'W001', 'Shift A (06:00 - 14:00)', '+91 98765 40004', '1995-05-18', 'B-', 'Miners Row 14, Jharia', 'Zone C', 'Drill Operator');

INSERT INTO environment_readings (id, zone_id, mq2, mq4, mq7, mq9, mq135, temperature, flame_detected, recorded_at)
VALUES
    ('22222222-2222-2222-2222-222222222201', 'zone-a', 45, 110, 15, 35, 60, 23.5, FALSE, CURRENT_TIMESTAMP),
    ('22222222-2222-2222-2222-222222222202', 'zone-b', 52, 135, 18, 42, 65, 26.8, FALSE, CURRENT_TIMESTAMP),
    ('22222222-2222-2222-2222-222222222203', 'zone-c', 78, 240, 28, 58, 85, 31.2, FALSE, CURRENT_TIMESTAMP),
    ('22222222-2222-2222-2222-222222222204', 'zone-d', 40, 95, 12, 30, 55, 28.4, FALSE, CURRENT_TIMESTAMP);

INSERT INTO ppe_entry_logs (id, external_scan_id, worker_id, worker_name, helmet, vest, gloves, boots, cap_lamp, gas_detector, self_rescuer, compliant, access_granted, face_confidence, gate_id, gps_lat, gps_lng, geo_location, incident_reason, offline_synced, scanned_at)
VALUES
    ('33333333-3333-3333-3333-333333333301', 'seed-scan-w001-1', 'W001', 'Deepika', TRUE, TRUE, TRUE, TRUE, TRUE, TRUE, TRUE, TRUE, TRUE, 0.98, 'Turnstile-01', 23.795, 86.430, 'Portal 01 Incline Shaft [23.795°N, 86.430°E]', NULL, FALSE, CURRENT_TIMESTAMP),
    ('33333333-3333-3333-3333-333333333302', 'seed-scan-w002-1', 'W002', 'Rajesh Kumar', TRUE, TRUE, TRUE, TRUE, TRUE, TRUE, TRUE, TRUE, TRUE, 0.97, 'Turnstile-01', 23.795, 86.430, 'Portal 01 Incline Shaft [23.795°N, 86.430°E]', NULL, FALSE, CURRENT_TIMESTAMP),
    ('33333333-3333-3333-3333-333333333303', 'seed-scan-w003-1', 'W003', 'Sunita Murmu', TRUE, TRUE, TRUE, TRUE, TRUE, TRUE, TRUE, TRUE, TRUE, 0.99, 'Turnstile-01', 23.795, 86.430, 'Portal 01 Incline Shaft [23.795°N, 86.430°E]', NULL, FALSE, CURRENT_TIMESTAMP),
    ('33333333-3333-3333-3333-333333333304', 'seed-scan-w004-1', 'W004', 'Amit Singh', TRUE, FALSE, TRUE, TRUE, TRUE, TRUE, TRUE, FALSE, FALSE, 0.95, 'Turnstile-02', 23.798, 86.435, 'Portal 02 North Shaft [23.798°N, 86.435°E]', 'High-Vis Vest Missing / Unzipped', FALSE, CURRENT_TIMESTAMP - INTERVAL '2' DAY),
    ('33333333-3333-3333-3333-333333333305', 'seed-scan-w004-2', 'W004', 'Amit Singh', FALSE, TRUE, TRUE, TRUE, TRUE, TRUE, TRUE, FALSE, FALSE, 0.94, 'Turnstile-02', 23.798, 86.435, 'Portal 02 North Shaft [23.798°N, 86.435°E]', 'Helmet Chin Strap Unbuckled', FALSE, CURRENT_TIMESTAMP - INTERVAL '6' DAY),
    ('33333333-3333-3333-3333-333333333306', 'seed-scan-w004-3', 'W004', 'Amit Singh', TRUE, FALSE, FALSE, TRUE, TRUE, TRUE, TRUE, FALSE, FALSE, 0.93, 'Turnstile-02', 23.798, 86.435, 'Portal 02 North Shaft [23.798°N, 86.435°E]', 'Vest & Heavy-Duty Gloves Missing', FALSE, CURRENT_TIMESTAMP - INTERVAL '11' DAY),
    ('33333333-3333-3333-3333-333333333307', 'seed-scan-w005-1', 'W005', 'Vikram Oraon', TRUE, TRUE, TRUE, TRUE, TRUE, TRUE, TRUE, TRUE, TRUE, 0.98, 'Turnstile-01', 23.795, 86.430, 'Portal 01 Incline Shaft [23.795°N, 86.430°E]', NULL, FALSE, CURRENT_TIMESTAMP),
    ('33333333-3333-3333-3333-333333333308', 'seed-scan-w006-1', 'W006', 'Manoj Mahato', TRUE, TRUE, FALSE, TRUE, TRUE, TRUE, TRUE, FALSE, FALSE, 0.96, 'Turnstile-01', 23.795, 86.430, 'Portal 01 Incline Shaft [23.795°N, 86.430°E]', 'Heavy-Duty Gloves Missing', FALSE, CURRENT_TIMESTAMP - INTERVAL '3' DAY),
    ('33333333-3333-3333-3333-333333333309', 'seed-scan-w006-2', 'W006', 'Manoj Mahato', TRUE, FALSE, TRUE, TRUE, TRUE, TRUE, TRUE, FALSE, FALSE, 0.95, 'Turnstile-01', 23.795, 86.430, 'Portal 01 Incline Shaft [23.795°N, 86.430°E]', 'Reflective Safety Vest Missing', FALSE, CURRENT_TIMESTAMP - INTERVAL '9' DAY);

INSERT INTO attendance_records (id, worker_id, attendance_date, shift, status, entry_time, gate_id, gps_lat, gps_lng, geo_location, ppe_log_id)
VALUES
    ('44444444-4444-4444-4444-444444444401', 'W001', CURRENT_DATE, 'Shift A (06:00 - 14:00)', 'PRESENT', CURRENT_TIMESTAMP, 'Turnstile-01', 23.795, 86.430, 'Portal 01 Incline Shaft [23.795°N, 86.430°E]', '33333333-3333-3333-3333-333333333301'),
    ('44444444-4444-4444-4444-444444444402', 'W002', CURRENT_DATE, 'Shift A (06:00 - 14:00)', 'PRESENT', CURRENT_TIMESTAMP, 'Turnstile-01', 23.795, 86.430, 'Portal 01 Incline Shaft [23.795°N, 86.430°E]', '33333333-3333-3333-3333-333333333302'),
    ('44444444-4444-4444-4444-444444444403', 'W003', CURRENT_DATE, 'Shift A (06:00 - 14:00)', 'PRESENT', CURRENT_TIMESTAMP, 'Turnstile-01', 23.795, 86.430, 'Portal 01 Incline Shaft [23.795°N, 86.430°E]', '33333333-3333-3333-3333-333333333303'),
    ('44444444-4444-4444-4444-444444444404', 'W005', CURRENT_DATE, 'Shift A (06:00 - 14:00)', 'PRESENT', CURRENT_TIMESTAMP, 'Turnstile-01', 23.795, 86.430, 'Portal 01 Incline Shaft [23.795°N, 86.430°E]', '33333333-3333-3333-3333-333333333307');

INSERT INTO helmet_status (id, worker_id, worker_name, helmet_worn, recorded_at)
VALUES
    ('55555555-5555-5555-5555-555555555501', 'W001', 'Deepika', TRUE, CURRENT_TIMESTAMP),
    ('55555555-5555-5555-5555-555555555502', 'W002', 'Rajesh Kumar', TRUE, CURRENT_TIMESTAMP),
    ('55555555-5555-5555-5555-555555555503', 'W003', 'Sunita Murmu', TRUE, CURRENT_TIMESTAMP);

INSERT INTO wearable_readings (id, external_event_id, worker_id, worker_name, heart_rate, spo2, accel_x, accel_y, accel_z, fall_detected, sos_triggered, recorded_at)
VALUES
    ('66666666-6666-6666-6666-666666666601', 'seed-wear-w001', 'W001', 'Deepika', 82, 98, 0.02, 0.01, 0.99, FALSE, FALSE, CURRENT_TIMESTAMP),
    ('66666666-6666-6666-6666-666666666602', 'seed-wear-w002', 'W002', 'Rajesh Kumar', 76, 98, 0.01, 0.03, 0.98, FALSE, FALSE, CURRENT_TIMESTAMP),
    ('66666666-6666-6666-6666-666666666603', 'seed-wear-w003', 'W003', 'Sunita Murmu', 74, 99, 0.00, 0.02, 1.00, FALSE, FALSE, CURRENT_TIMESTAMP);
