/// Satu-satunya sumber konfigurasi API dan data kontak aplikasi.
///
/// Semua URL endpoint dibentuk dari [baseUrl] di file ini, sehingga
/// perubahan domain/endpoint cukup dilakukan di satu tempat.
class ApiConfig {
  const ApiConfig._();

  static const String baseUrl = 'https://ldiijambi.or.id/wp-json/wp/v2';
  static const String rootUrl = 'https://ldiijambi.or.id/wp-json/';
  static const String pagesPath = '/pages';
  static const String postsPath = '/posts';
  static const String categoriesPath = '/categories';
  static const String mediaPath = '/media';
  static const String commentsPath = '/comments';

  /// Kata kunci foto kegiatan LDII untuk banner beranda.
  static const String homePhotoSearch = 'ldii jambi';

  static const int pagesPerPage = 100;
  static const int postsPerPage = 10;
  static const Duration timeout = Duration(seconds: 20);

  static const String siteName = 'LDII Jambi';
  static const String siteTagline = 'Lembaga Dakwah Islam Indonesia';
  static const String siteUrl = 'https://ldiijambi.or.id';
  static const String phoneNumber = '+6282376999014';
  static const String phoneDisplay = '+62 823-7699-9014';
  static const String address =
      'Jl. Serindit II, Wijaya Pura, Kec. Jambi Selatan, Kota Jambi, Jambi';
  static const String mapsQuery =
      'DPW LDII Provinsi Jambi, Jl. Serindit II, Wijaya Pura, Jambi Selatan';

  static Uri endpoint(String path, [Map<String, String>? query]) =>
      Uri.parse('$baseUrl$path').replace(queryParameters: query);
}
