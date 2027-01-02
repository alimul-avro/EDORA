import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../../core/theme/edora_colors.dart';

enum EdoraLogoVariant { full, symbol }

/// The approved EDORA lockup: book-into-arrow mark plus `EDORA` wordmark and
/// "School Management System" tagline.
///
/// The mark is painted as a vector from the approved board geometry, so it stays
/// crisp at every size and can be reversed for dark surfaces. When the official
/// brand files are supplied, set them in Settings → Brand assets and they take
/// precedence here automatically.
class EdoraLogo extends ConsumerWidget {
  const EdoraLogo({
    super.key,
    this.size = 34,
    this.variant = EdoraLogoVariant.full,
    this.onDark,
    this.monochrome = false,
    this.showTagline = true,
    this.customAsset,
  });

  final double size;
  final EdoraLogoVariant variant;

  /// Reversed treatment for the navy sidebar. Follows the theme when it is not given.
  final bool? onDark;
  final bool monochrome;
  final bool showTagline;
  final String? customAsset;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final onDark = this.onDark ?? Theme.of(context).brightness == Brightness.dark;
    final configured = customAsset ??
        (onDark
            ? (settings.brandLogoLight.isNotEmpty ? settings.brandLogoDark : '')
            : settings.brandLogoLight);
    final assetPath = customAsset ?? (onDark ? settings.brandLogoDark : settings.brandLogoLight);

    final mark = SizedBox.square(
      dimension: size,
      child: configured.isNotEmpty
          ? Image.asset(
              assetPath,
              fit: BoxFit.contain,
              errorBuilder: (context, error, stack) => _paintedMark(onDark),
            )
          : _paintedMark(onDark),
    );

    if (variant == EdoraLogoVariant.symbol) return mark;

    final wordColor = onDark ? Colors.white : EdoraColors.primary;
    final taglineColor = onDark ? const Color(0xFFB9C6DA) : EdoraColors.mutedText;

    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: <Widget>[
        mark,
        SizedBox(width: size * 0.30),
        Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              'EDORA',
              textAlign: TextAlign.left,
              style: TextStyle(
                fontFamily: 'Inter',
                fontWeight: FontWeight.w700,
                fontSize: size * 0.62,
                letterSpacing: size * 0.055,
                height: 1.0,
                color: wordColor,
              ),
            ),
            if (showTagline)
              Padding(
                padding: EdgeInsets.only(top: size * 0.06),
                child: Text(
                  'School Management System',
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: size * 0.185,
                    letterSpacing: 0.2,
                    color: taglineColor,
                    height: 1.05,
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }

  Widget _paintedMark(bool onDark) => CustomPaint(
        painter: EdoraMarkPainter(onDark: onDark, monochrome: monochrome),
        size: Size.square(size),
      );
}

/// Vector rendition of the approved mark: an open book whose pages rise into an
/// upward arrow, in navy and EDORA teal.
class EdoraMarkPainter extends CustomPainter {
  const EdoraMarkPainter({this.onDark = false, this.monochrome = false});

  final bool onDark;
  final bool monochrome;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    final navy = onDark ? Colors.white : EdoraColors.primary;
    final teal = monochrome
        ? navy
        : (onDark ? const Color(0xFF2DD4BF) : EdoraColors.secondary);
    final paint = Paint()..style = PaintingStyle.fill;

    Offset p(double x, double y) => Offset(x * s, y * s);

    // Left page (navy) angled upward, the spine at x=0.5.
    final leftPage = Path()
      ..moveTo(p(0.50, 0.30).dx, p(0.50, 0.30).dy)
      ..lineTo(p(0.10, 0.55).dx, p(0.10, 0.55).dy)
      ..quadraticBezierTo(p(0.09, 0.56).dx, p(0.09, 0.57).dy, p(0.09, 0.62).dx, p(0.09, 0.62).dy)
      ..lineTo(p(0.09, 0.86).dx, p(0.09, 0.86).dy)
      ..quadraticBezierTo(p(0.30, 0.80).dx, p(0.30, 0.80).dy, p(0.50, 0.90).dx, p(0.50, 0.90).dy)
      ..lineTo(p(0.50, 0.90).dx, p(0.50, 0.90).dy)
      ..close();
    canvas.drawPath(leftPage, paint..color = navy);

    // Right page (teal), slightly offset for the fold.
    final rightPage = Path()
      ..moveTo(p(0.52, 0.34).dx, p(0.52, 0.34).dy)
      ..lineTo(p(0.90, 0.56).dx, p(0.90, 0.56).dy)
      ..quadraticBezierTo(p(0.91, 0.58).dx, p(0.91, 0.60).dy, p(0.91, 0.64).dx, p(0.91, 0.64).dy)
      ..lineTo(p(0.91, 0.87).dx, p(0.91, 0.87).dy)
      ..quadraticBezierTo(p(0.72, 0.82).dx, p(0.72, 0.82).dy, p(0.52, 0.92).dx, p(0.52, 0.92).dy)
      ..close();
    canvas.drawPath(rightPage, paint..color = teal.withValues(alpha: monochrome ? 1 : 0.92));

    // Arrow shaft rising out of the pages with a head at the top right.
    final shaft = Path()
      ..moveTo(p(0.26, 0.70).dx, p(0.26, 0.70).dy)
      ..lineTo(p(0.58, 0.38).dx, p(0.58, 0.38).dy)
      ..lineTo(p(0.67, 0.47).dx, p(0.67, 0.47).dy)
      ..lineTo(p(0.35, 0.79).dx, p(0.35, 0.79).dy)
      ..close();
    canvas.drawPath(shaft, paint..color = onDark ? Colors.white : const Color(0xFFF8FAFC));

    final head = Path()
      ..moveTo(p(0.62, 0.16).dx, p(0.62, 0.16).dy)
      ..lineTo(p(0.94, 0.14).dx, p(0.94, 0.14).dy)
      ..lineTo(p(0.92, 0.46).dx, p(0.92, 0.46).dy)
      ..lineTo(p(0.78, 0.32).dx, p(0.78, 0.32).dy)
      ..lineTo(p(0.62, 0.16).dx, p(0.62, 0.16).dy)
      ..close();
    canvas.drawPath(head, paint..color = monochrome ? navy : teal);

    // Spine highlight.
    canvas.drawLine(
      p(0.505, 0.34),
      p(0.505, 0.90),
      Paint()
        ..color = onDark ? EdoraColors.darkBorder : Colors.white.withValues(alpha: 0.9)
        ..strokeWidth = s * 0.022
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant EdoraMarkPainter oldDelegate) =>
      oldDelegate.onDark != onDark || oldDelegate.monochrome != monochrome;
}
