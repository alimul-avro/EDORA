import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:edora/core/constants/app_constants.dart';

void main() {
  test('the version used by the updater matches pubspec.yaml', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    final match = RegExp(r'^version:\s*([0-9.]+)', multiLine: true)
        .firstMatch(pubspec);
    expect(AppInfo.version, match?.group(1));
  });
}
