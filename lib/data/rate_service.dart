/// 联网汇率查询服务。
///
/// 数据源：open.er-api.com（免费、无需 API Key、支持 HTTPS）。
/// 失败时由 UI 降级为手动输入汇率。
library;

import 'dart:convert';

import 'package:http/http.dart' as http;

class ExchangeRateService {
  ExchangeRateService({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  /// 查询汇率：1 单位 [from] = ? 单位 [to]。
  ///
  /// 例：fetchRate(from: 'JPY', to: 'CNY') → 0.0490（1 日元 = 0.049 人民币）。
  /// 数据源返回 1 CNY = 20.4 JPY，取倒数即可。
  Future<double> fetchRate({required String from, required String to}) async {
    final uri = Uri.parse('https://open.er-api.com/v6/latest/$to');
    final res = await _client.get(uri).timeout(const Duration(seconds: 6));
    if (res.statusCode != 200) {
      throw Exception('汇率服务不可用（${res.statusCode}）');
    }
    final body = jsonDecode(res.body) as Map<String, dynamic>;
    if (body['result'] != 'success') {
      throw Exception('汇率服务返回错误');
    }
    final rates = body['rates'] as Map<String, dynamic>;
    final inverted = rates[from]; // 1 to = ? from
    if (inverted == null) {
      throw Exception('不支持的币种 $from');
    }
    final x = (inverted as num).toDouble();
    if (x <= 0) throw Exception('汇率数据无效');
    return 1 / x;
  }
}
