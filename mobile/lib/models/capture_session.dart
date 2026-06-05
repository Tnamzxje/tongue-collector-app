class CaptureSession {
  const CaptureSession({
    required this.sessionId,
    required this.patientCode,
    required this.ageGroup,
    required this.gender,
    required this.department,
    required this.deviceName,
    required this.captureTime,
    required this.consentStatus,
    required this.uploadStatus,
  });

  final String sessionId;
  final String patientCode;
  final String ageGroup;
  final String gender;
  final String department;
  final String deviceName;
  final DateTime captureTime;
  final bool consentStatus;
  final String uploadStatus;

  factory CaptureSession.fromJson(Map<String, dynamic> json) {
    return CaptureSession(
      sessionId: json['session_id'] as String,
      patientCode: json['patient_code'] as String,
      ageGroup: json['age_group'] as String,
      gender: json['gender'] as String,
      department: json['department'] as String,
      deviceName: json['device_name'] as String,
      captureTime: DateTime.parse(json['capture_time'] as String),
      consentStatus: json['consent_status'] as bool,
      uploadStatus: json['upload_status'] as String,
    );
  }

  factory CaptureSession.local({
    required String sessionId,
    required SessionDraft draft,
    required DateTime captureTime,
    required bool consentStatus,
    required String uploadStatus,
  }) {
    return CaptureSession(
      sessionId: sessionId,
      patientCode: draft.patientCode,
      ageGroup: draft.ageGroup,
      gender: draft.gender,
      department: draft.department,
      deviceName: draft.deviceName,
      captureTime: captureTime,
      consentStatus: consentStatus,
      uploadStatus: uploadStatus,
    );
  }
}

class SessionDraft {
  const SessionDraft({
    required this.patientCode,
    required this.ageGroup,
    required this.gender,
    required this.department,
    required this.deviceName,
  });

  static const pendingPatientCode = 'LOCAL_BN_PENDING';

  final String patientCode;
  final String ageGroup;
  final String gender;
  final String department;
  final String deviceName;

  factory SessionDraft.fromJson(Map<String, dynamic> json) {
    return SessionDraft(
      patientCode: json['patient_code'] as String? ?? pendingPatientCode,
      ageGroup: json['age_group'] as String,
      gender: json['gender'] as String,
      department: json['department'] as String,
      deviceName: json['device_name'] as String? ?? 'Unknown Android Device',
    );
  }

  SessionDraft copyWith({
    String? patientCode,
    String? ageGroup,
    String? gender,
    String? department,
    String? deviceName,
  }) {
    return SessionDraft(
      patientCode: patientCode ?? this.patientCode,
      ageGroup: ageGroup ?? this.ageGroup,
      gender: gender ?? this.gender,
      department: department ?? this.department,
      deviceName: deviceName ?? this.deviceName,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'patient_code': patientCode,
      'age_group': ageGroup,
      'gender': gender,
      'department': department,
      'device_name': deviceName,
    };
  }

  Map<String, dynamic> toCreateJson({
    required bool consentStatus,
    String? sessionId,
    DateTime? captureTime,
  }) {
    final trimmedPatientCode = patientCode.trim();
    final trimmedDeviceName = deviceName.trim();
    return {
      if (sessionId != null) 'session_id': sessionId,
      if (trimmedPatientCode.isNotEmpty &&
          trimmedPatientCode != pendingPatientCode)
        'patient_code': trimmedPatientCode,
      'age_group': ageGroup,
      'gender': gender,
      'department': department,
      'device_name': trimmedDeviceName.isEmpty
          ? 'Unknown Android Device'
          : trimmedDeviceName,
      'capture_time': (captureTime ?? DateTime.now()).toUtc().toIso8601String(),
      'consent_status': consentStatus,
    };
  }
}
