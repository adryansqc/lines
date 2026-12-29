import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_html/flutter_html.dart';
import 'package:url_launcher/url_launcher.dart';

import '../utils/html_utils.dart';

/// Merender konten HTML WordPress dengan gaya yang mengikuti tema aplikasi.
class HtmlContent extends StatelessWidget {
  const HtmlContent({super.key, required this.html});

  final String html;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final textColor = scheme.onSurface;
    final muted = scheme.onSurfaceVariant;
    final primary = scheme.primary;

    return Html(
      data: html,
      extensions: const [_ContentImageExtension()],
      onLinkTap: (url, attributes, element) async {
        if (url == null || url.isEmpty) return;
        final uri = Uri.tryParse(url);
        if (uri == null) return;
        final messenger = ScaffoldMessenger.maybeOf(context);
        final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
        if (!ok) {
          messenger?.showSnackBar(
            const SnackBar(content: Text('Tidak dapat membuka tautan.')),
          );
        }
      },
      style: {
        'body': Style(
          margin: Margins.zero,
          padding: HtmlPaddings.zero,
          fontFamily: 'Poppins',
          fontSize: FontSize(14.5),
          color: textColor,
          lineHeight: const LineHeight(1.75),
        ),
        'p': Style(
          margin: Margins.only(bottom: 12),
          fontFamily: 'Poppins',
          fontSize: FontSize(14.5),
          color: textColor,
          lineHeight: const LineHeight(1.75),
          textAlign: TextAlign.justify,
        ),
        'h1': Style(
          fontFamily: 'Poppins',
          fontSize: FontSize(22),
          fontWeight: FontWeight.w700,
          color: textColor,
          lineHeight: const LineHeight(1.35),
          margin: Margins.only(top: 16, bottom: 8),
        ),
        'h2': Style(
          fontFamily: 'Poppins',
          fontSize: FontSize(19),
          fontWeight: FontWeight.w700,
          color: textColor,
          lineHeight: const LineHeight(1.35),
          margin: Margins.only(top: 16, bottom: 8),
        ),
        'h3': Style(
          fontFamily: 'Poppins',
          fontSize: FontSize(17),
          fontWeight: FontWeight.w600,
          color: textColor,
          lineHeight: const LineHeight(1.4),
          margin: Margins.only(top: 14, bottom: 6),
        ),
        'h4': Style(
          fontFamily: 'Poppins',
          fontSize: FontSize(15.5),
          fontWeight: FontWeight.w600,
          color: textColor,
          margin: Margins.only(top: 12, bottom: 6),
        ),
        'strong': Style(fontWeight: FontWeight.w700, color: textColor),
        'b': Style(fontWeight: FontWeight.w700, color: textColor),
        'a': Style(color: primary, textDecoration: TextDecoration.underline),
        'li': Style(
          margin: Margins.only(bottom: 6),
          fontFamily: 'Poppins',
          fontSize: FontSize(14.5),
          color: textColor,
          lineHeight: const LineHeight(1.7),
        ),
        'blockquote': Style(
          margin: Margins.symmetric(vertical: 10),
          padding: HtmlPaddings.only(left: 14),
          border: Border(left: BorderSide(color: primary, width: 3)),
          color: muted,
          fontStyle: FontStyle.italic,
          fontFamily: 'Poppins',
          fontSize: FontSize(14),
          lineHeight: const LineHeight(1.7),
        ),
        'figcaption': Style(
          fontFamily: 'Poppins',
          fontSize: FontSize(12),
          color: muted,
          textAlign: TextAlign.center,
        ),
      },
    );
  }
}

/// Merender gambar konten WordPress selebar kolom dengan cache dan sudut membulat.
class _ContentImageExtension extends HtmlExtension {
  const _ContentImageExtension();

  @override
  Set<String> get supportedTags => const {'img'};

  @override
  bool matches(ExtensionContext context) {
    if (context.elementName != 'img') return false;
    final src = context.attributes['src'];
    if (src == null || src.isEmpty) return false;
    final uri = Uri.tryParse(src);
    if (uri == null) return false;
    return uri.scheme == 'http' || uri.scheme == 'https';
  }

  @override
  StyledElement prepare(
    ExtensionContext context,
    List<StyledElement> children,
  ) {
    return ImageElement(
      name: context.elementName,
      children: children,
      style: Style(),
      node: context.node,
      elementId: context.id,
      src: context.attributes['src'] ?? '',
      alt: context.attributes['alt'],
      width: null,
      height: null,
    );
  }

  @override
  InlineSpan build(ExtensionContext context) {
    final element = context.styledElement as ImageElement;
    return WidgetSpan(
      alignment: PlaceholderAlignment.middle,
      child: _ContentImage(
        imageUrl: HtmlUtils.upgradeImageUrl(element.src),
        alt: element.alt ?? '',
      ),
    );
  }
}

class _ContentImage extends StatelessWidget {
  const _ContentImage({required this.imageUrl, required this.alt});

  final String imageUrl;
  final String alt;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final placeholderColor = scheme.surfaceContainerHighest.withValues(
      alpha: 0.6,
    );

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: CachedNetworkImage(
          imageUrl: imageUrl,
          width: double.infinity,
          fit: BoxFit.fitWidth,
          fadeInDuration: const Duration(milliseconds: 250),
          placeholder: (context, url) => Container(
            height: 180,
            alignment: Alignment.center,
            color: placeholderColor,
            child: const SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(strokeWidth: 2.4),
            ),
          ),
          errorWidget: (context, url, error) => Container(
            height: 140,
            alignment: Alignment.center,
            color: placeholderColor,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.broken_image_outlined,
                  color: scheme.onSurfaceVariant,
                ),
                if (alt.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    alt,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 11.5,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
