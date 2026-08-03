class HistoryRecord {
  final String id;
  final DateTime timestamp;
  final String mode;
  final String? question;
  final String response;
  final double? confidence;

  HistoryRecord(
      {required this.id,
      required this.timestamp,
      required this.mode,
      this.question,
      required this.response,
      this.confidence});
  Map<String, dynamic> toMap() => {
        'id': id,
        'timestamp': timestamp.toIso8601String(),
        'mode': mode,
        'question': question,
        'response': response,
        'confidence': confidence
      };
  factory HistoryRecord.fromMap(Map map) => HistoryRecord(
      id: map['id'],
      timestamp: DateTime.parse(map['timestamp']),
      mode: map['mode'],
      question: map['question'],
      response: map['response'],
      confidence: map['confidence']?.toDouble());
}
