import 'package:flutter/material.dart';

import '../models/wp_page.dart';

/// Ikon, warna aksen, dan judul pendek untuk setiap halaman LDII Jambi.
class PageMeta {
  const PageMeta({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
}

const List<String> _prioritasHalaman = [
  'profil-ldii-jambi',
  'sejarah-ldii',
  'visi-misi-ldii',
  'alamat-kontak-dpw-ldii-jambi',
  'lokasi-sekretariat',
];

PageMeta metaForPage(String slug, {String fallbackTitle = ''}) {
  switch (slug) {
    case 'profil-ldii-jambi':
      return const PageMeta(
        icon: Icons.account_balance_rounded,
        color: Color(0xFF1B7A3D),
        title: 'Profil LDII Jambi',
        subtitle: 'Tentang organisasi',
      );
    case 'sejarah-ldii':
      return const PageMeta(
        icon: Icons.history_edu_rounded,
        color: Color(0xFFB4791F),
        title: 'Sejarah LDII',
        subtitle: 'Perjalanan dan berdirinya LDII',
      );
    case 'visi-misi-ldii':
      return const PageMeta(
        icon: Icons.flag_rounded,
        color: Color(0xFF0E7490),
        title: 'Visi & Misi LDII',
        subtitle: 'Visi, misi, dan strategi organisasi',
      );
    case 'alamat-kontak-dpw-ldii-jambi':
      return const PageMeta(
        icon: Icons.contact_phone_rounded,
        color: Color(0xFFC9962E),
        title: 'Alamat & Kontak',
        subtitle: 'Hubungi DPW LDII Jambi',
      );
    case 'lokasi-sekretariat':
      return const PageMeta(
        icon: Icons.location_on_rounded,
        color: Color(0xFFC0392B),
        title: 'Lokasi Sekretariat',
        subtitle: 'Alamat dan petunjuk arah',
      );
    default:
      return PageMeta(
        icon: Icons.article_rounded,
        color: const Color(0xFF4B6B57),
        title: fallbackTitle.isEmpty ? 'Halaman' : fallbackTitle,
        subtitle: 'Informasi LDII Jambi',
      );
  }
}

/// Halaman siap tampil: tanpa halaman teknis, diurutkan sesuai prioritas menu.
List<WpPage> visiblePages(List<WpPage> pages) {
  final result = pages.where((page) => !page.isHidden).toList();
  int rank(WpPage page) {
    final posisi = _prioritasHalaman.indexOf(page.slug);
    return posisi == -1 ? _prioritasHalaman.length : posisi;
  }

  final berurutan = List<WpPage>.of(result);
  berurutan.sort((a, b) {
    final diff = rank(a).compareTo(rank(b));
    return diff != 0 ? diff : result.indexOf(a).compareTo(result.indexOf(b));
  });
  return berurutan;
}
