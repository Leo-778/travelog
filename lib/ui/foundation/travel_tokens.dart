/// 旅账 UI v3 的非颜色设计 token。
library;

abstract final class TravelSpacing {
  static const xxs = 4.0;
  static const xs = 8.0;
  static const sm = 12.0;
  static const md = 16.0;
  static const lg = 20.0;
  static const xl = 24.0;
  static const xxl = 32.0;
}

abstract final class TravelRadii {
  static const control = 10.0;
  static const tile = 14.0;
  static const panel = 18.0;
  static const dock = 24.0;
}

abstract final class TravelMotion {
  static const press = Duration(milliseconds: 120);
  static const control = Duration(milliseconds: 180);
  static const overlay = Duration(milliseconds: 240);
}

abstract final class TravelTouch {
  static const minimum = 48.0;
}
