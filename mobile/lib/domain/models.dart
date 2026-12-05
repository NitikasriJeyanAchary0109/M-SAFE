enum MsafeRole {
  mineWorker('mine_worker', 'Mine Worker', 'Miner Worker ID', '/worker'),
  shiftIncharge('shift_incharge', 'Shift In Charge', 'Shift In Charge ID', '/shift-in-charge'),
  safetyOfficer('safety_officer', 'Safety Officer', 'Safety Officer ID', '/safety-officer'),
  mineManager('mine_manager', 'Mine Manager', 'Mine Manager ID', '/manager');

  const MsafeRole(this.code, this.label, this.idLabel, this.homeRoute);
  final String code;
  final String label;
  final String idLabel;
  final String homeRoute;

  bool get isStaff => this != MsafeRole.mineWorker;
  bool get isOfficerOrManager => this == MsafeRole.safetyOfficer || this == MsafeRole.mineManager;

  static MsafeRole fromCode(String? code) {
    return MsafeRole.values.firstWhere(
      (r) => r.code == (code ?? '').trim().toLowerCase(),
      orElse: () => MsafeRole.mineWorker,
    );
  }
}

class UserProfile {
  const UserProfile({
    required this.id,
    required this.role,
    required this.name,
    required this.shift,
    required this.phone,
    required this.dob,
    required this.bloodGroup,
    required this.address,
    required this.workingArea,
    this.designation = '',
    this.assignedZone,
    this.rfidTag,
  });

  final String id;
  final MsafeRole role;
  final String name;
  final String shift;
  final String phone;
  final String dob;
  final String bloodGroup;
  final String address;
  final String workingArea;
  final String designation;
  final String? assignedZone;
  final String? rfidTag;

  factory UserProfile.fromJson(Map<String, dynamic> j) => UserProfile(
        id: (j['id'] ?? '').toString(),
        role: MsafeRole.fromCode(j['role']?.toString()),
        name: (j['name'] ?? '').toString(),
        shift: (j['shift'] ?? '').toString(),
        phone: (j['phone'] ?? '').toString(),
        dob: (j['dob'] ?? '').toString(),
        bloodGroup: (j['blood_group'] ?? '').toString(),
        address: (j['address'] ?? '').toString(),
        workingArea: (j['working_area'] ?? '').toString(),
        designation: (j['designation'] ?? '').toString(),
        assignedZone: j['assigned_zone']?.toString(),
        rfidTag: j['rfid_tag']?.toString(),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'role': role.code,
        'name': name,
        'shift': shift,
        'phone': phone,
        'dob': dob,
        'blood_group': bloodGroup,
        'address': address,
        'working_area': workingArea,
        'designation': designation,
        'assigned_zone': assignedZone,
        'rfid_tag': rfidTag,
      };
}

class AchievementBadge {
  const AchievementBadge({
    required this.kind,
    required this.label,
    required this.unlocked,
    required this.reason,
  });

  final String kind;
  final String label;
  final bool unlocked;
  final String reason;

  factory AchievementBadge.fromJson(Map<String, dynamic> j) => AchievementBadge(
        kind: (j['kind'] ?? 'shield').toString(),
        label: (j['label'] ?? '').toString(),
        unlocked: j['unlocked'] == true,
        reason: (j['reason'] ?? '').toString(),
      );
}

class SafetyAlert {
  const SafetyAlert({
    required this.id,
    required this.type,
    required this.severity,
    required this.message,
    required this.resolved,
    required this.createdAt,
    this.workerId,
    this.workerName,
    this.zoneId,
    this.resolvedBy,
    this.resolutionNote,
  });

  final String id;
  final String type;
  final String severity;
  final String message;
  final bool resolved;
  final String createdAt;
  final String? workerId;
  final String? workerName;
  final String? zoneId;
  final String? resolvedBy;
  final String? resolutionNote;

  bool get isCritical => severity.toLowerCase() == 'critical';

  factory SafetyAlert.fromJson(Map<String, dynamic> j) => SafetyAlert(
        id: (j['id'] ?? '').toString(),
        type: (j['type'] ?? 'ppe').toString(),
        severity: (j['severity'] ?? 'warning').toString(),
        message: (j['message'] ?? '').toString(),
        resolved: j['resolved'] == true,
        createdAt: (j['created_at'] ?? '').toString(),
        workerId: j['worker_id']?.toString(),
        workerName: j['worker_name']?.toString(),
        zoneId: j['zone_id']?.toString(),
        resolvedBy: j['resolved_by']?.toString(),
        resolutionNote: j['resolution_note']?.toString(),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type,
        'severity': severity,
        'message': message,
        'resolved': resolved,
        'created_at': createdAt,
        'worker_id': workerId,
        'worker_name': workerName,
        'zone_id': zoneId,
        'resolved_by': resolvedBy,
        'resolution_note': resolutionNote,
      };
}

class ComplianceLogItem {
  const ComplianceLogItem({
    required this.id,
    required this.workerId,
    required this.workerName,
    required this.helmet,
    required this.vest,
    required this.gloves,
    required this.boots,
    required this.capLamp,
    required this.gasDetector,
    required this.selfRescuer,
    required this.compliant,
    required this.accessGranted,
    required this.missingItems,
    required this.timestamp,
    this.gateId,
    this.gpsLat,
    this.gpsLng,
    this.geoLocation,
    this.incidentReason,
    this.offlineSynced = false,
  });

  final String id;
  final String workerId;
  final String workerName;
  final bool helmet;
  final bool vest;
  final bool gloves;
  final bool boots;
  final bool capLamp;
  final bool gasDetector;
  final bool selfRescuer;
  final bool compliant;
  final bool accessGranted;
  final List<String> missingItems;
  final String timestamp;
  final String? gateId;
  final double? gpsLat;
  final double? gpsLng;
  final String? geoLocation;
  final String? incidentReason;
  final bool offlineSynced;

  factory ComplianceLogItem.fromJson(Map<String, dynamic> j) => ComplianceLogItem(
        id: (j['id'] ?? '').toString(),
        workerId: (j['worker_id'] ?? '').toString(),
        workerName: (j['worker_name'] ?? '').toString(),
        helmet: j['helmet'] == true,
        vest: j['vest'] == true,
        gloves: j['gloves'] == true,
        boots: j['boots'] == true,
        capLamp: j['cap_lamp'] != false,
        gasDetector: j['gas_detector'] != false,
        selfRescuer: j['self_rescuer'] != false,
        compliant: j['compliant'] == true,
        accessGranted: j['access_granted'] == true,
        missingItems: (j['missing_items'] as List? ?? []).map((e) => e.toString()).toList(),
        timestamp: (j['timestamp'] ?? '').toString(),
        gateId: j['gate_id']?.toString(),
        gpsLat: (j['gps_lat'] as num?)?.toDouble(),
        gpsLng: (j['gps_lng'] as num?)?.toDouble(),
        geoLocation: j['geo_location']?.toString(),
        incidentReason: j['incident_reason']?.toString(),
        offlineSynced: j['offline_synced'] == true,
      );
}

class ChatSource {
  const ChatSource({required this.ref, required this.title, required this.source});
  final String ref;
  final String title;
  final String source;

  factory ChatSource.fromJson(Map<String, dynamic> j) => ChatSource(
        ref: (j['ref'] ?? '').toString(),
        title: (j['title'] ?? '').toString(),
        source: (j['source'] ?? '').toString(),
      );
}

class ChatReportCard {
  const ChatReportCard({
    required this.id,
    required this.title,
    required this.type,
    required this.periodLabel,
    required this.scope,
  });

  final String id;
  final String title;
  final String type;
  final String periodLabel;
  final String scope;

  factory ChatReportCard.fromJson(Map<String, dynamic> j) => ChatReportCard(
        id: (j['id'] ?? '').toString(),
        title: (j['title'] ?? '').toString(),
        type: (j['type'] ?? '').toString(),
        periodLabel: (j['period_label'] ?? '').toString(),
        scope: (j['scope'] ?? '').toString(),
      );
}

class ChatMessage {
  const ChatMessage({
    required this.fromMe,
    required this.text,
    this.sources = const [],
    this.report,
    this.notice,
  });

  final bool fromMe;
  final String text;
  final List<ChatSource> sources;
  final ChatReportCard? report;
  final String? notice;
}
