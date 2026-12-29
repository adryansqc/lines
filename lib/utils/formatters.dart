const List<String> _namaBulan = [
  'Januari',
  'Februari',
  'Maret',
  'April',
  'Mei',
  'Juni',
  'Juli',
  'Agustus',
  'September',
  'Oktober',
  'November',
  'Desember',
];

/// Format tanggal Indonesia, contoh: `22 Desember 2026` atau `22 Desember 2026 • 21.02 WIB`.
String formatTanggal(DateTime? date, {bool withTime = false}) {
  if (date == null) return '';
  final local = date.toLocal();
  final tanggal = '${local.day} ${_namaBulan[local.month - 1]} ${local.year}';
  if (!withTime) return tanggal;
  final jam = local.hour.toString().padLeft(2, '0');
  final menit = local.minute.toString().padLeft(2, '0');
  return '$tanggal • $jam.$menit WIB';
}
