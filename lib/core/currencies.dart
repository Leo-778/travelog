/// 币种库：内置全球币种（ISO 4217 全部流通货币，代码 + 中文名 + 使用国家/地区）。
///
/// 用户在设置页管理"启用列表"，记账/选本币时只显示启用的币种；
/// 添加货币与选择默认币种时可搜中文名、代码、国家/地区名（如"新西兰"→ NZD）。
library;

class CurrencyInfo {
  const CurrencyInfo(this.code, this.zhName, this.countries);

  final String code;
  final String zhName;

  /// 使用该货币的国家/地区中文名（用于搜索与展示）。
  final List<String> countries;
}

/// 全球币种表（按洲分组，覆盖 ISO 4217 全部流通货币）。
const allCurrencies = <CurrencyInfo>[
  // ---------- 亚洲 ----------
  CurrencyInfo('CNY', '人民币', ['中国大陆']),
  CurrencyInfo('HKD', '港元', ['中国香港']),
  CurrencyInfo('MOP', '澳门元', ['中国澳门']),
  CurrencyInfo('TWD', '新台币', ['中国台湾']),
  CurrencyInfo('JPY', '日元', ['日本']),
  CurrencyInfo('KRW', '韩元', ['韩国']),
  CurrencyInfo('KPW', '朝鲜元', ['朝鲜']),
  CurrencyInfo('MNT', '蒙古图格里克', ['蒙古']),
  CurrencyInfo('SGD', '新加坡元', ['新加坡']),
  CurrencyInfo('MYR', '马来西亚林吉特', ['马来西亚']),
  CurrencyInfo('THB', '泰铢', ['泰国']),
  CurrencyInfo('VND', '越南盾', ['越南']),
  CurrencyInfo('LAK', '老挝基普', ['老挝']),
  CurrencyInfo('KHR', '柬埔寨瑞尔', ['柬埔寨']),
  CurrencyInfo('MMK', '缅甸元', ['缅甸']),
  CurrencyInfo('IDR', '印度尼西亚盾', ['印度尼西亚']),
  CurrencyInfo('PHP', '菲律宾比索', ['菲律宾']),
  CurrencyInfo('BND', '文莱元', ['文莱']),
  CurrencyInfo('INR', '印度卢比', ['印度', '不丹']),
  CurrencyInfo('BDT', '孟加拉塔卡', ['孟加拉国']),
  CurrencyInfo('PKR', '巴基斯坦卢比', ['巴基斯坦']),
  CurrencyInfo('LKR', '斯里兰卡卢比', ['斯里兰卡']),
  CurrencyInfo('NPR', '尼泊尔卢比', ['尼泊尔']),
  CurrencyInfo('BTN', '不丹努尔特鲁姆', ['不丹']),
  CurrencyInfo('MVR', '马尔代夫拉菲亚', ['马尔代夫']),
  CurrencyInfo('AFN', '阿富汗尼', ['阿富汗']),
  CurrencyInfo('IRR', '伊朗里亚尔', ['伊朗']),
  CurrencyInfo('IQD', '伊拉克第纳尔', ['伊拉克']),
  CurrencyInfo('SYP', '叙利亚镑', ['叙利亚']),
  CurrencyInfo('LBP', '黎巴嫩镑', ['黎巴嫩']),
  CurrencyInfo('JOD', '约旦第纳尔', ['约旦']),
  CurrencyInfo('ILS', '以色列新谢克尔', ['以色列', '巴勒斯坦']),
  CurrencyInfo('SAR', '沙特里亚尔', ['沙特阿拉伯']),
  CurrencyInfo('AED', '阿联酋迪拉姆', ['阿联酋']),
  CurrencyInfo('KWD', '科威特第纳尔', ['科威特']),
  CurrencyInfo('BHD', '巴林第纳尔', ['巴林']),
  CurrencyInfo('QAR', '卡塔尔里亚尔', ['卡塔尔']),
  CurrencyInfo('OMR', '阿曼里亚尔', ['阿曼']),
  CurrencyInfo('YER', '也门里亚尔', ['也门']),
  CurrencyInfo('KZT', '哈萨克斯坦坚戈', ['哈萨克斯坦']),
  CurrencyInfo('UZS', '乌兹别克斯坦苏姆', ['乌兹别克斯坦']),
  CurrencyInfo('KGS', '吉尔吉斯斯坦索姆', ['吉尔吉斯斯坦']),
  CurrencyInfo('TJS', '塔吉克斯坦索莫尼', ['塔吉克斯坦']),
  CurrencyInfo('TMT', '土库曼斯坦马纳特', ['土库曼斯坦']),
  CurrencyInfo('AZN', '阿塞拜疆马纳特', ['阿塞拜疆']),
  CurrencyInfo('GEL', '格鲁吉亚拉里', ['格鲁吉亚']),
  CurrencyInfo('AMD', '亚美尼亚德拉姆', ['亚美尼亚']),

  // ---------- 欧洲 ----------
  CurrencyInfo('EUR', '欧元', [
    '德国', '法国', '意大利', '西班牙', '荷兰', '比利时', '奥地利',
    '爱尔兰', '葡萄牙', '希腊', '芬兰', '斯洛伐克', '斯洛文尼亚',
    '爱沙尼亚', '拉脱维亚', '立陶宛', '卢森堡', '马耳他', '塞浦路斯', '克罗地亚',
  ]),
  CurrencyInfo('GBP', '英镑', ['英国', '泽西岛', '根西岛', '马恩岛']),
  CurrencyInfo('GIP', '直布罗陀镑', ['直布罗陀']),
  CurrencyInfo('CHF', '瑞士法郎', ['瑞士', '列支敦士登']),
  CurrencyInfo('SEK', '瑞典克朗', ['瑞典']),
  CurrencyInfo('NOK', '挪威克朗', ['挪威']),
  CurrencyInfo('DKK', '丹麦克朗', ['丹麦', '法罗群岛', '格陵兰']),
  CurrencyInfo('ISK', '冰岛克朗', ['冰岛']),
  CurrencyInfo('PLN', '波兰兹罗提', ['波兰']),
  CurrencyInfo('CZK', '捷克克朗', ['捷克']),
  CurrencyInfo('HUF', '匈牙利福林', ['匈牙利']),
  CurrencyInfo('RON', '罗马尼亚列伊', ['罗马尼亚']),
  CurrencyInfo('BGN', '保加利亚列弗', ['保加利亚']),
  CurrencyInfo('RSD', '塞尔维亚第纳尔', ['塞尔维亚']),
  CurrencyInfo('BAM', '波黑可兑换马克', ['波黑']),
  CurrencyInfo('MKD', '北马其顿第纳尔', ['北马其顿']),
  CurrencyInfo('ALL', '阿尔巴尼亚列克', ['阿尔巴尼亚']),
  CurrencyInfo('MDL', '摩尔多瓦列伊', ['摩尔多瓦']),
  CurrencyInfo('UAH', '乌克兰格里夫纳', ['乌克兰']),
  CurrencyInfo('BYN', '白俄罗斯卢布', ['白俄罗斯']),
  CurrencyInfo('RUB', '俄罗斯卢布', ['俄罗斯']),
  CurrencyInfo('TRY', '土耳其里拉', ['土耳其']),

  // ---------- 北美洲 / 中美洲 / 加勒比 ----------
  CurrencyInfo('USD', '美元', [
    '美国', '厄瓜多尔', '巴拿马', '萨尔瓦多', '东帝汶',
    '津巴布韦', '马绍尔群岛', '密克罗尼西亚', '帕劳',
  ]),
  CurrencyInfo('CAD', '加拿大元', ['加拿大']),
  CurrencyInfo('MXN', '墨西哥比索', ['墨西哥']),
  CurrencyInfo('GTQ', '危地马拉格查尔', ['危地马拉']),
  CurrencyInfo('BZD', '伯利兹元', ['伯利兹']),
  CurrencyInfo('HNL', '洪都拉斯伦皮拉', ['洪都拉斯']),
  CurrencyInfo('SVC', '萨尔瓦多科朗', ['萨尔瓦多']),
  CurrencyInfo('NIO', '尼加拉瓜科多巴', ['尼加拉瓜']),
  CurrencyInfo('CRC', '哥斯达黎加科朗', ['哥斯达黎加']),
  CurrencyInfo('PAB', '巴拿马巴波亚', ['巴拿马']),
  CurrencyInfo('CUP', '古巴比索', ['古巴']),
  CurrencyInfo('DOP', '多米尼加比索', ['多米尼加']),
  CurrencyInfo('HTG', '海地古德', ['海地']),
  CurrencyInfo('JMD', '牙买加元', ['牙买加']),
  CurrencyInfo('BBD', '巴巴多斯元', ['巴巴多斯']),
  CurrencyInfo('TTD', '特立尼达和多巴哥元', ['特立尼达和多巴哥']),
  CurrencyInfo('BMD', '百慕大元', ['百慕大']),
  CurrencyInfo('BSD', '巴哈马元', ['巴哈马']),
  CurrencyInfo('KYD', '开曼群岛元', ['开曼群岛']),
  CurrencyInfo('XCD', '东加勒比元', [
    '安提瓜和巴布达', '多米尼克', '格林纳达', '圣基茨和尼维斯',
    '圣卢西亚', '圣文森特和格林纳丁斯',
  ]),
  CurrencyInfo('ANG', '荷属安的列斯盾', ['库拉索', '荷属圣马丁']),
  CurrencyInfo('AWG', '阿鲁巴弗罗林', ['阿鲁巴']),

  // ---------- 南美洲 ----------
  CurrencyInfo('BRL', '巴西雷亚尔', ['巴西']),
  CurrencyInfo('ARS', '阿根廷比索', ['阿根廷']),
  CurrencyInfo('CLP', '智利比索', ['智利']),
  CurrencyInfo('PEN', '秘鲁索尔', ['秘鲁']),
  CurrencyInfo('COP', '哥伦比亚比索', ['哥伦比亚']),
  CurrencyInfo('VES', '委内瑞拉玻利瓦尔', ['委内瑞拉']),
  CurrencyInfo('BOB', '玻利维亚诺', ['玻利维亚']),
  CurrencyInfo('PYG', '巴拉圭瓜拉尼', ['巴拉圭']),
  CurrencyInfo('UYU', '乌拉圭比索', ['乌拉圭']),
  CurrencyInfo('GYD', '圭亚那元', ['圭亚那']),
  CurrencyInfo('SRD', '苏里南元', ['苏里南']),

  // ---------- 大洋洲 ----------
  CurrencyInfo('AUD', '澳大利亚元', ['澳大利亚', '基里巴斯', '瑙鲁', '图瓦卢']),
  CurrencyInfo('NZD', '新西兰元', ['新西兰', '库克群岛', '纽埃', '皮特凯恩群岛', '托克劳']),
  CurrencyInfo('FJD', '斐济元', ['斐济']),
  CurrencyInfo('PGK', '巴布亚新几内亚基那', ['巴布亚新几内亚']),
  CurrencyInfo('SBD', '所罗门群岛元', ['所罗门群岛']),
  CurrencyInfo('VUV', '瓦努阿图瓦图', ['瓦努阿图']),
  CurrencyInfo('WST', '萨摩亚塔拉', ['萨摩亚']),
  CurrencyInfo('TOP', '汤加潘加', ['汤加']),
  CurrencyInfo('XPF', '太平洋法郎', ['法属波利尼西亚', '新喀里多尼亚', '瓦利斯和富图纳']),

  // ---------- 非洲 ----------
  CurrencyInfo('EGP', '埃及镑', ['埃及']),
  CurrencyInfo('MAD', '摩洛哥迪拉姆', ['摩洛哥', '西撒哈拉']),
  CurrencyInfo('DZD', '阿尔及利亚第纳尔', ['阿尔及利亚']),
  CurrencyInfo('TND', '突尼斯第纳尔', ['突尼斯']),
  CurrencyInfo('LYD', '利比亚第纳尔', ['利比亚']),
  CurrencyInfo('SDG', '苏丹镑', ['苏丹']),
  CurrencyInfo('SSP', '南苏丹镑', ['南苏丹']),
  CurrencyInfo('ERN', '厄立特里亚纳克法', ['厄立特里亚']),
  CurrencyInfo('DJF', '吉布提法郎', ['吉布提']),
  CurrencyInfo('ETB', '埃塞俄比亚比尔', ['埃塞俄比亚']),
  CurrencyInfo('KES', '肯尼亚先令', ['肯尼亚']),
  CurrencyInfo('TZS', '坦桑尼亚先令', ['坦桑尼亚']),
  CurrencyInfo('UGX', '乌干达先令', ['乌干达']),
  CurrencyInfo('RWF', '卢旺达法郎', ['卢旺达']),
  CurrencyInfo('BIF', '布隆迪法郎', ['布隆迪']),
  CurrencyInfo('SOS', '索马里先令', ['索马里']),
  CurrencyInfo('MGA', '马达加斯加阿里亚里', ['马达加斯加']),
  CurrencyInfo('MUR', '毛里求斯卢比', ['毛里求斯']),
  CurrencyInfo('SCR', '塞舌尔卢比', ['塞舌尔']),
  CurrencyInfo('KMF', '科摩罗法郎', ['科摩罗']),
  CurrencyInfo('CVE', '佛得角埃斯库多', ['佛得角']),
  CurrencyInfo('STN', '圣多美和普林西比多布拉', ['圣多美和普林西比']),
  CurrencyInfo('GMD', '冈比亚达拉西', ['冈比亚']),
  CurrencyInfo('GNF', '几内亚法郎', ['几内亚']),
  CurrencyInfo('SLE', '塞拉利昂利昂', ['塞拉利昂']),
  CurrencyInfo('LRD', '利比里亚元', ['利比里亚']),
  CurrencyInfo('GHS', '加纳塞地', ['加纳']),
  CurrencyInfo('NGN', '尼日利亚奈拉', ['尼日利亚']),
  CurrencyInfo('XOF', '西非法郎', [
    '塞内加尔', '科特迪瓦', '马里', '布基纳法索',
    '尼日尔', '贝宁', '多哥', '几内亚比绍',
  ]),
  CurrencyInfo('XAF', '中非法郎', [
    '喀麦隆', '加蓬', '刚果共和国', '乍得', '中非', '赤道几内亚',
  ]),
  CurrencyInfo('CDF', '刚果法郎', ['刚果民主共和国']),
  CurrencyInfo('AOA', '安哥拉宽扎', ['安哥拉']),
  CurrencyInfo('ZMW', '赞比亚克瓦查', ['赞比亚']),
  CurrencyInfo('MWK', '马拉维克瓦查', ['马拉维']),
  CurrencyInfo('MZN', '莫桑比克梅蒂卡尔', ['莫桑比克']),
  CurrencyInfo('ZWL', '津巴布韦元', ['津巴布韦']),
  CurrencyInfo('BWP', '博茨瓦纳普拉', ['博茨瓦纳']),
  CurrencyInfo('NAD', '纳米比亚元', ['纳米比亚']),
  CurrencyInfo('ZAR', '南非兰特', ['南非', '莱索托', '纳米比亚', '斯威士兰']),
  CurrencyInfo('LSL', '莱索托洛蒂', ['莱索托']),
  CurrencyInfo('SZL', '斯威士兰里兰吉尼', ['斯威士兰']),
  CurrencyInfo('MRU', '毛里塔尼亚乌吉亚', ['毛里塔尼亚']),

  // ---------- 其他 ----------
  CurrencyInfo('FKP', '福克兰群岛镑', ['福克兰群岛']),
  CurrencyInfo('SHP', '圣赫勒拿镑', ['圣赫勒拿']),
];

/// 默认启用（旅行高频币种）。
const defaultEnabledCurrencies = [
  'CNY', 'USD', 'EUR', 'JPY', 'KRW', 'THB', 'HKD', 'TWD',
  'SGD', 'MYR', 'VND', 'IDR', 'PHP', 'AUD', 'GBP',
];

final Map<String, CurrencyInfo> _byCode = {
  for (final c in allCurrencies) c.code: c,
};

/// 中文名（未知代码回退为代码本身）。
String zhNameOf(String code) => _byCode[code]?.zhName ?? code;

/// 展示标签："日元 JPY"
String currencyLabel(String code) => '${zhNameOf(code)} $code';

/// 国家/地区名展示："日本"
String countryLabel(String code) => _byCode[code]?.countries.join('、') ?? '';

/// 搜索币种：匹配中文名、代码（不区分大小写）或任一国家/地区名。
/// 空查询返回全部。
List<CurrencyInfo> searchCurrencies(String query) {
  final q = query.trim();
  if (q.isEmpty) return allCurrencies;
  final lower = q.toLowerCase();
  return allCurrencies.where((c) {
    if (c.code.toLowerCase().contains(lower)) return true;
    if (c.zhName.contains(q)) return true;
    return c.countries.any((n) => n.contains(q));
  }).toList();
}
