/// 测试环境数据库工厂初始化（sqlite3 2.4.6 无内置二进制）。
///
/// Windows 上指向系统自带 winsqlite3.dll（ABI 兼容，无需额外下载）；
/// flutter_test 的 FakeAsync 环境必须用同线程工厂（noIsolate: true）。
library;

import 'dart:ffi';
import 'dart:io';

import 'package:sqlite3/open.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

export 'package:sqflite_common/sqflite.dart'
    show Database, inMemoryDatabasePath;

void initTestDatabaseFactory({bool noIsolate = false}) {
  if (Platform.isWindows) {
    open.overrideFor(
      OperatingSystem.windows,
      () => DynamicLibrary.open('winsqlite3.dll'),
    );
  }
  sqfliteFfiInit();
  databaseFactory = noIsolate ? databaseFactoryFfiNoIsolate : databaseFactoryFfi;
}
