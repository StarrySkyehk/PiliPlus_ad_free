import 'package:PiliPlus/utils/vip_exp.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('VipExpHelper.todayKey', () {
    test('uses UTC+8 (Beijing/HK) date boundary', () {
      expect(
        VipExpHelper.todayKey(DateTime.utc(2026, 12, 22, 15, 59, 59)),
        '2026-12-22',
      );
      expect(
        VipExpHelper.todayKey(DateTime.utc(2026, 12, 22, 16, 0, 0)),
        '2026-12-23',
      );
    });
  });

  group('VipExpHelper.isAlreadyClaimedError', () {
    test('recognizes already-claimed server code and messages', () {
      expect(VipExpHelper.isAlreadyClaimedError(69198, null), isTrue);
      expect(VipExpHelper.isAlreadyClaimedError(-1, '今日已领取'), isTrue);
      expect(VipExpHelper.isAlreadyClaimedError(100, '请勿重复领取'), isTrue);
      expect(VipExpHelper.isAlreadyClaimedError(100, '已达今日上限'), isTrue);
      expect(VipExpHelper.isAlreadyClaimedError(-1, '网络错误'), isFalse);
      expect(VipExpHelper.isAlreadyClaimedError(null, null), isFalse);
    });
  });
}
