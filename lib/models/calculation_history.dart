class CalculationHistoryItem {
  final String formulaTitle;
  final String inputSummary;
  final String resultSummary;
  final String expression;
  final DateTime timestamp;

  const CalculationHistoryItem({
    required this.formulaTitle,
    required this.inputSummary,
    required this.resultSummary,
    required this.expression,
    required this.timestamp,
  });

  Map<String, dynamic> toJson() {
    return {
      'formulaTitle': formulaTitle,
      'inputSummary': inputSummary,
      'resultSummary': resultSummary,
      'expression': expression,
      'timestamp': timestamp.toIso8601String(),
    };
  }

  factory CalculationHistoryItem.fromJson(Map<String, dynamic> json) {
    return CalculationHistoryItem(
      formulaTitle: (json['formulaTitle'] as String?) ?? '',
      inputSummary: (json['inputSummary'] as String?) ?? '',
      resultSummary: (json['resultSummary'] as String?) ?? '',
      expression: (json['expression'] as String?) ?? '',
      timestamp:
          DateTime.tryParse((json['timestamp'] as String?) ?? '') ??
          DateTime.now(),
    );
  }
}
