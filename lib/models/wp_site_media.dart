import '../utils/parse_utils.dart';

/// Logo dan foto LDII yang diambil dari API WordPress.
class WpSiteMedia {
  const WpSiteMedia({required this.logoUrl, required this.photoUrl});

  final String logoUrl;
  final String photoUrl;

  bool get hasLogo => logoUrl.isNotEmpty;
  bool get hasPhoto => photoUrl.isNotEmpty;

  factory WpSiteMedia.fromJson(Map<String, dynamic> json) {
    return WpSiteMedia(
      logoUrl: asString(json['logoUrl']),
      photoUrl: asString(json['photoUrl']),
    );
  }

  Map<String, dynamic> toJson() => {'logoUrl': logoUrl, 'photoUrl': photoUrl};
}
