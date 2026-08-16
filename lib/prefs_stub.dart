/// 原生平台（Android/iOS）偏好存储：基于 SharedPreferences。
library;

import 'package:shared_preferences/shared_preferences.dart';

Future<int?> readLastCategoryId() async {
  final prefs = await SharedPreferences.getInstance();
  return prefs.getInt('last_category_id');
}

Future<void> writeLastCategoryId(int id) async {
  final prefs = await SharedPreferences.getInstance();
  await prefs.setInt('last_category_id', id);
}

Future<String?> readString(String key) async {
  final prefs = await SharedPreferences.getInstance();
  return prefs.getString(key);
}

Future<void> writeString(String key, String value) async {
  final prefs = await SharedPreferences.getInstance();
  await prefs.setString(key, value);
}
