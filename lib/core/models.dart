/// 旅账核心领域模型（纯 Dart，无任何外部依赖）。
///
/// 金额约定：一律使用**最小货币单位（分）**的整数 [int] 存储，
/// 例如 ¥123.45 -> 12345，¥4800 -> 480000。
/// 杜绝浮点误差，是记账软件的地基决策。
///
/// id 为 SQLite 自增主键；尚未持久化的对象 id = 0。
library;

enum SplitMode { solo, equal, custom }

/// 旅行 = 账本容器
class Trip {
  const Trip({
    this.id = 0,
    required this.title,
    this.destination,
    this.startDate,
    this.endDate,
    this.baseCurrency = 'CNY',
    this.entryCurrency,
    this.memberCount = 1,
    this.isArchived = false,
    this.updatedAt,
  });

  final int id;
  final String title;
  final String? destination;
  final DateTime? startDate;
  final DateTime? endDate;

  /// 本币 ISO 4217（统计口径货币）
  final String baseCurrency;

  /// 常用消费币种；不改变已有账目的本币口径。
  final String? entryCurrency;
  String get defaultEntryCurrency => entryCurrency ?? baseCurrency;

  /// 参与人数（报告"人均"用）
  final int memberCount;
  final bool isArchived;

  /// 最后修改时间（UTC）：创建/改名/归档/记账变动时自动刷新，
  /// 用于首页按"年月"自动分组（iOS 备忘录样式）。
  final DateTime? updatedAt;

  Trip copyWith({
    String? title,
    String? destination,
    DateTime? startDate,
    DateTime? endDate,
    String? baseCurrency,
    String? entryCurrency,
    int? memberCount,
    bool? isArchived,
    DateTime? updatedAt,
  }) {
    return Trip(
      id: id,
      title: title ?? this.title,
      destination: destination ?? this.destination,
      startDate: startDate ?? this.startDate,
      endDate: endDate ?? this.endDate,
      baseCurrency: baseCurrency ?? this.baseCurrency,
      entryCurrency: entryCurrency ?? this.entryCurrency,
      memberCount: memberCount ?? this.memberCount,
      isArchived: isArchived ?? this.isArchived,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}

/// 分类（App 级全局，两级：parentId 为 null 即一级分类）
class Category {
  const Category({
    this.id = 0,
    this.parentId,
    required this.name,
    this.icon = '',
    this.color = '',
    this.isSystem = false,
    this.isHidden = false,
    this.orderIndex = 0,
  });

  final int id;
  final int? parentId;
  final String name;
  final String icon;
  final String color;
  final bool isSystem;
  final bool isHidden;
  final int orderIndex;
}

/// 账目
class Expense {
  const Expense({
    this.id = 0,
    required this.tripId,
    required this.categoryId,
    required this.amountMinor,
    required this.currency,
    required this.exchangeRate,
    required this.totalBaseMinor,
    required this.myShareMinor,
    required this.splitMode,
    required this.occurredAtUtc,
    this.note,
    this.tzOffsetMinutes = 480,
  });

  final int id;
  final int tripId;
  final int categoryId;

  /// 账单总额（原币种，分）
  final int amountMinor;

  /// 原币种 ISO 4217
  final String currency;

  /// 汇率：1 外币 = ? 本币
  final double exchangeRate;

  /// 账单总额折算本币（分）
  final int totalBaseMinor;

  /// 我的份额（本币，分）★ 统计与报告口径
  final int myShareMinor;

  final SplitMode splitMode;

  /// 消费发生时间（UTC）
  final DateTime occurredAtUtc;

  final String? note;

  /// 旅行当地时区偏移（分钟），用于按当地日期分组
  final int tzOffsetMinutes;
}

/// 分摊明细（splitMode != solo 时存在）
///
/// 命名为 ExpenseSplit 以避免与 Flutter material 的 Split 曲线类冲突。
class ExpenseSplit {
  const ExpenseSplit({
    this.id = 0,
    required this.expenseId,
    this.memberName,
    required this.shareMinor,
    this.isMe = false,
  });

  final int id;
  final int expenseId;
  final String? memberName;
  final int shareMinor;
  final bool isMe;
}

/// 旅行默认汇率表
class ExchangeRate {
  const ExchangeRate({
    this.id = 0,
    required this.tripId,
    required this.currency,
    required this.rate,
  });

  final int id;
  final int tripId;
  final String currency;
  final double rate;
}
