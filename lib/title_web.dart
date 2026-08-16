/// Web 平台的标题设置（用于启动自检：标签页标题变化即 JS 已执行）。
library;

import 'package:web/web.dart' as web;

void setDocumentTitle(String title) {
  web.document.title = title;
}
