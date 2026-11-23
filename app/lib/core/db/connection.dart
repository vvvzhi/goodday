import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// 打开应用数据库（后台 isolate 执行 IO，避免阻塞 UI 线程）。
QueryExecutor openAppConnection() {
  return LazyDatabase(() async {
    final Directory dir = await getApplicationSupportDirectory();
    final File file = File(p.join(dir.path, 'goodday.sqlite'));
    return NativeDatabase.createInBackground(file);
  });
}
