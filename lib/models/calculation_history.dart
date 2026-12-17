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
}
