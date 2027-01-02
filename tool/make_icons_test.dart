import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:edora/core/theme/edora_colors.dart';
import 'package:edora/shared/widgets/edora_logo.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Draws the app icons from the same mark the app shows, for Windows, Android and the README.
/// It is a test only because that is how Flutter can draw without a window. Run it with
///
///     flutter test tool/make_icons_test.dart
///
/// whenever the mark or the brand colours change, and commit the files it writes.
enum _Shape {
  /// Navy with round corners, edge to edge.
  tile,

  /// The same with Android's usual room around it.
  launcher,

  /// Only the mark, inside the part that no launcher cuts off. The navy is the background layer.
  foreground,
}

Future<Uint8List> _png(int pixels, _Shape shape) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  final size = pixels.toDouble();
  final (margin, mark) = switch (shape) {
    _Shape.tile => (0.0, 0.74),
    _Shape.launcher => (size * 0.07, 0.64),
    _Shape.foreground => (0.0, 0.50),
  };
  if (shape != _Shape.foreground) {
    final tile = Rect.fromLTWH(margin, margin, size - 2 * margin, size - 2 * margin);
    canvas.drawRRect(
      RRect.fromRectAndRadius(tile, Radius.circular(tile.width * 0.22)),
      Paint()..color = EdoraColors.primary,
    );
  }
  // The mark is not in the middle of its own square, so this puts its middle in ours.
  final side = size * mark;
  canvas.translate(size / 2 - side * 0.515, size / 2 - side * 0.53);
  const EdoraMarkPainter(onDark: true).paint(canvas, Size.square(side));
  final image = await recorder.endRecording().toImage(pixels, pixels);
  return (await image.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List();
}

/// An .ico is a small table of contents followed by the pictures.
Uint8List _ico(Map<int, Uint8List> pictures) {
  final head = ByteData(6 + 16 * pictures.length)
    ..setUint16(2, 1, Endian.little)
    ..setUint16(4, pictures.length, Endian.little);
  var offset = head.lengthInBytes;
  for (final (i, MapEntry(key: size, value: png)) in pictures.entries.indexed) {
    final at = 6 + 16 * i;
    head
      ..setUint8(at, size == 256 ? 0 : size)
      ..setUint8(at + 1, size == 256 ? 0 : size)
      ..setUint16(at + 4, 1, Endian.little)
      ..setUint16(at + 6, 32, Endian.little)
      ..setUint32(at + 8, png.length, Endian.little)
      ..setUint32(at + 12, offset, Endian.little);
    offset += png.length;
  }
  return Uint8List.fromList(<int>[...head.buffer.asUint8List(), for (final png in pictures.values) ...png]);
}

void main() {
  testWidgets('draw the app icons', (tester) async {
    await tester.runAsync(() async {
      const android = 'android/app/src/main/res';
      for (final (density, scale) in const <(String, double)>[
        ('mdpi', 1),
        ('hdpi', 1.5),
        ('xhdpi', 2),
        ('xxhdpi', 3),
        ('xxxhdpi', 4),
      ]) {
        final folder = '$android/mipmap-$density';
        File('$folder/ic_launcher.png').writeAsBytesSync(await _png((48 * scale).round(), _Shape.launcher));
        File('$folder/ic_launcher_foreground.png').writeAsBytesSync(await _png((108 * scale).round(), _Shape.foreground));
      }
      File('windows/runner/resources/app_icon.ico').writeAsBytesSync(_ico(<int, Uint8List>{
        for (final size in const <int>[16, 20, 24, 32, 40, 48, 64, 128, 256]) size: await _png(size, _Shape.tile),
      }));
      File('docs/branding/edora-icon.png').writeAsBytesSync(await _png(256, _Shape.tile));
    });
  });
}
