/// The three visual treatments available for preview, PNG and PDF exports.
enum ReportTemplate { journeyPoster, minimalBill, socialStory }

extension ReportTemplateDetails on ReportTemplate {
  String get storageKey => switch (this) {
    ReportTemplate.journeyPoster => 'journey_poster',
    ReportTemplate.minimalBill => 'minimal_bill',
    ReportTemplate.socialStory => 'social_story',
  };

  String get label => switch (this) {
    ReportTemplate.journeyPoster => '旅程海报',
    ReportTemplate.minimalBill => '极简账单',
    ReportTemplate.socialStory => '故事卡',
  };

  String get description => switch (this) {
    ReportTemplate.journeyPoster => '有旅行感的编辑部排版',
    ReportTemplate.minimalBill => '克制、清晰，数据优先',
    ReportTemplate.socialStory => '适合发到社交平台',
  };

  static ReportTemplate fromStorage(String? value) {
    return ReportTemplate.values.firstWhere(
      (template) => template.storageKey == value,
      orElse: () => ReportTemplate.journeyPoster,
    );
  }
}
