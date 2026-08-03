class AppSettings {
  final double speechRate;
  final double pitch;
  final String language;
  final bool vibration;
  final bool automaticDescription;
  final bool continuousDetection;
  final int cooldownSeconds;
  final bool highContrast;
  final bool darkTheme;
  final double textScale;
  final String emergencyName;
  final String emergencyPhone;
  final String emergencyMessage;
  final bool saveHistory;
  final bool saveImages;
  final bool includeLocation;
  final bool dataSaving;
  final String backendUrl;
  final bool privacyAcknowledged;

  const AppSettings({
    this.speechRate = .45,
    this.pitch = 1,
    this.language = 'en-US',
    this.vibration = true,
    this.automaticDescription = false,
    this.continuousDetection = false,
    this.cooldownSeconds = 8,
    this.highContrast = true,
    this.darkTheme = true,
    this.textScale = 1.1,
    this.emergencyName = '',
    this.emergencyPhone = '',
    this.emergencyMessage = 'I need assistance.',
    this.saveHistory = true,
    this.saveImages = false,
    this.includeLocation = false,
    this.dataSaving = true,
    this.backendUrl = 'http://127.0.0.1:8000',
    this.privacyAcknowledged = false,
  });

  AppSettings copyWith(
          {double? speechRate,
          double? pitch,
          String? language,
          bool? vibration,
          bool? automaticDescription,
          bool? continuousDetection,
          int? cooldownSeconds,
          bool? highContrast,
          bool? darkTheme,
          double? textScale,
          String? emergencyName,
          String? emergencyPhone,
          String? emergencyMessage,
          bool? saveHistory,
          bool? saveImages,
          bool? includeLocation,
          bool? dataSaving,
          String? backendUrl,
          bool? privacyAcknowledged}) =>
      AppSettings(
        speechRate: speechRate ?? this.speechRate,
        pitch: pitch ?? this.pitch,
        language: language ?? this.language,
        vibration: vibration ?? this.vibration,
        automaticDescription: automaticDescription ?? this.automaticDescription,
        continuousDetection: continuousDetection ?? this.continuousDetection,
        cooldownSeconds: cooldownSeconds ?? this.cooldownSeconds,
        highContrast: highContrast ?? this.highContrast,
        darkTheme: darkTheme ?? this.darkTheme,
        textScale: textScale ?? this.textScale,
        emergencyName: emergencyName ?? this.emergencyName,
        emergencyPhone: emergencyPhone ?? this.emergencyPhone,
        emergencyMessage: emergencyMessage ?? this.emergencyMessage,
        saveHistory: saveHistory ?? this.saveHistory,
        saveImages: saveImages ?? this.saveImages,
        includeLocation: includeLocation ?? this.includeLocation,
        dataSaving: dataSaving ?? this.dataSaving,
        backendUrl: backendUrl ?? this.backendUrl,
        privacyAcknowledged: privacyAcknowledged ?? this.privacyAcknowledged,
      );

  Map<String, dynamic> toMap() => {
        'speechRate': speechRate,
        'pitch': pitch,
        'language': language,
        'vibration': vibration,
        'automaticDescription': automaticDescription,
        'continuousDetection': continuousDetection,
        'cooldownSeconds': cooldownSeconds,
        'highContrast': highContrast,
        'darkTheme': darkTheme,
        'textScale': textScale,
        'emergencyName': emergencyName,
        'emergencyPhone': emergencyPhone,
        'emergencyMessage': emergencyMessage,
        'saveHistory': saveHistory,
        'saveImages': saveImages,
        'includeLocation': includeLocation,
        'dataSaving': dataSaving,
        'backendUrl': backendUrl,
        'privacyAcknowledged': privacyAcknowledged,
      };

  factory AppSettings.fromMap(Map map) => AppSettings(
        speechRate: (map['speechRate'] ?? .45).toDouble(),
        pitch: (map['pitch'] ?? 1).toDouble(),
        language: map['language'] ?? 'en-US',
        vibration: map['vibration'] ?? true,
        automaticDescription: map['automaticDescription'] ?? false,
        continuousDetection: map['continuousDetection'] ?? false,
        cooldownSeconds: map['cooldownSeconds'] ?? 8,
        highContrast: map['highContrast'] ?? true,
        darkTheme: map['darkTheme'] ?? true,
        textScale: (map['textScale'] ?? 1.1).toDouble(),
        emergencyName: map['emergencyName'] ?? '',
        emergencyPhone: map['emergencyPhone'] ?? '',
        emergencyMessage: map['emergencyMessage'] ?? 'I need assistance.',
        saveHistory: map['saveHistory'] ?? true,
        saveImages: map['saveImages'] ?? false,
        includeLocation: map['includeLocation'] ?? false,
        dataSaving: map['dataSaving'] ?? true,
        backendUrl: (map['backendUrl'] == null ||
                map['backendUrl'] == 'http://192.168.1.3:8000')
            ? 'http://127.0.0.1:8000'
            : map['backendUrl'],
        privacyAcknowledged: map['privacyAcknowledged'] ?? false,
      );
}
