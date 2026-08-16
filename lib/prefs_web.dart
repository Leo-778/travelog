/// Web 平台偏好存储：直接使用浏览器 localStorage。
///
/// 绕开 shared_preferences 插件：其旧版 web 实现未注册 dart2wasm 支持，
/// 在 Flutter wasm 构建下会抛 MissingPluginException。
library;

import 'package:web/web.dart' as web;

Future<int?> readLastCategoryId() async {
  final value = web.window.localStorage.getItem('last_category_id');
  return value == null ? null : int.tryParse(value);
}

Future<void> writeLastCategoryId(int id) async {
  web.window.localStorage.setItem('last_category_id', '$id');
}

Future<String?> readString(String key) async {
  return web.window.localStorage.getItem(key);
}

Future<void> writeString(String key, String value) async {
  web.window.localStorage.setItem(key, value);
}
