// Bahettiğim fonsiyon bu
String formatYearMonth(DateTime date) {
  final month = date.month.toString().padLeft(2, '0');
  return '${date.year}-$month';
}

/// Birde bu
/// Toplam tutarı kuruş cinsinden aşağı yuvarlayarak böler;
/// artan kuruşlar grup sahibine kalır.
Map<String, double> calculateShares({
  required double totalPrice,
  required List<String> memberIds,
  required String ownerId,
}) {
  final uniqueMembers = memberIds.toSet().toList();
  if (uniqueMembers.isEmpty) return {};

  final totalCents = (totalPrice * 100).round();
  final baseCents = totalCents ~/ uniqueMembers.length;
  final remainderCents = totalCents % uniqueMembers.length;
  final ownerKey = uniqueMembers.contains(ownerId)
      ? ownerId
      : uniqueMembers.first;

  return {
    for (final memberId in uniqueMembers)
      memberId:
          (baseCents + (memberId == ownerKey ? remainderCents : 0)) / 100.0,
  };
}
