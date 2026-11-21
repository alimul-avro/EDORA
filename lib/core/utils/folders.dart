import 'package:flutter/foundation.dart';

import 'formatters.dart';

/// Clock helpers so persistence code can be pinned in tests.
DateTime nowLocal() => DateTime.now();

String nowStamp() => Formatters.isoDateTime(nowLocal());

String nowDate() => Formatters.isoDate(nowLocal());

/// Whether the running build can pick files from the OS.
bool get supportsFilePicker => !kIsWeb;
