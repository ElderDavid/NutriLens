class WeighedItem {
  WeighedItem(this.name, this.measured, {this.low, this.high}) {
    final hasRange = low != null && high != null;
    if (name.trim().isEmpty ||
        !measured.isFinite ||
        measured < 0 ||
        ((low == null) != (high == null)) ||
        (!hasRange && measured == 0) ||
        (hasRange &&
            (!low!.isFinite || !high!.isFinite || low! <= 0 || high! < low!))) {
      throw const FormatException('Comparación de gramos inválida');
    }
  }
  final String name;
  final double measured;
  final double? low, high;
  bool get missed => low == null;
  bool get absent => measured == 0;
  double? get midpoint => missed ? null : (low! + high!) / 2;
  double? get difference => missed ? null : midpoint! - measured;
  bool get covered => !missed && measured >= low! && measured <= high!;

  Map<String, Object?> toJson() =>
      {'name': name, 'measured': measured, 'low': low, 'high': high};
  factory WeighedItem.fromJson(Map<String, dynamic> row) =>
      WeighedItem(row['name'] as String, (row['measured'] as num).toDouble(),
          low: (row['low'] as num?)?.toDouble(),
          high: (row['high'] as num?)?.toDouble());
}
