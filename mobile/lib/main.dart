import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'shell.dart';
export 'reading.dart';
export 'shell.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  if (kIsWeb) WidgetsBinding.instance.ensureSemantics();
  runApp(const SametamShell());
}
