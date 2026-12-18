import 'dart:io';

import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void initPlatformDatabaseFactory() {
  if (Platform.isWindows || Platform.isLinux) {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  }
  // Android, iOS, and macOS use the native sqflite plugin databaseFactory.
}
