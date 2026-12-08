/// What each collection point category (jenis layanan) offers. The server
/// derives the category from the point's name; these texts explain it.
const Map<String, String> kServiceDescriptions = {
  'bank_sampah':
      'Menerima setoran barang bekas yang sudah dipilah, lalu menimbang dan mencatat nilainya.',
  'ups':
      'Unit pengolahan sampah tingkat kawasan yang memilah dan mengolah sampah sebelum dikirim lebih lanjut.',
  'tps':
      'Tempat pengolahan atau penampungan sementara sebelum sampah diangkut ke tempat pengolahan berikutnya.',
  'tpa': 'Tempat pemrosesan akhir untuk sampah yang tidak dapat didaur ulang.',
  'kompos': 'Mengolah sampah organik menjadi kompos.',
  'depo': 'Depo penampungan sampah dari permukiman sekitar.',
  'lainnya': 'Titik pengumpulan barang bekas lainnya.',
};

String serviceDescription(String category) =>
    kServiceDescriptions[category] ?? kServiceDescriptions['lainnya']!;

/// Formats a coordinate as "-6.368300, 106.831200".
String formatCoordinates(double latitude, double longitude) =>
    '${latitude.toStringAsFixed(6)}, ${longitude.toStringAsFixed(6)}';

/// "800 m" below one kilometre, otherwise "1,2 km".
String formatDistance(double km) {
  if (km < 1) return '${(km * 1000).round()} m';
  return '${km.toStringAsFixed(1).replaceAll('.', ',')} km';
}
