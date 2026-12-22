import 'package:PiliPlus/http/loading_state.dart';
import 'package:PiliPlus/http/user.dart';
import 'package:PiliPlus/models/user/info.dart';
import 'package:PiliPlus/utils/accounts.dart';
import 'package:PiliPlus/utils/storage.dart';
import 'package:PiliPlus/utils/storage_pref.dart';
import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';

abstract final class VipExpHelper {
  static bool _isClaiming = false;

  /// Bilibili daily VIP experience resets at 00:00 UTC+8 (Beijing/HK time).
  static String todayKey([DateTime? now]) {
    final beijing = (now ?? DateTime.now()).toUtc().add(
      const Duration(hours: 8),
    );
    final y = beijing.year.toString().padLeft(4, '0');
    final m = beijing.month.toString().padLeft(2, '0');
    final d = beijing.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  /// Returns true when the server indicates today's VIP exp was already claimed.
  static bool isAlreadyClaimedError(int? code, String? errMsg) {
    if (code == 69198) return true;
    if (errMsg == null) return false;
    return errMsg.contains('已领取') ||
        errMsg.contains('重复') ||
        errMsg.contains('上限');
  }

  /// Marks today's VIP experience as claimed for the current account.
  static Future<void> markClaimedToday([int? mid]) {
    final targetMid = mid ?? Accounts.main.mid;
    return Pref.setLastVipExpAddDate(targetMid, todayKey());
  }

  /// Automatically claims daily Bilibili Big Member (VIP) experience once per
  /// UTC+8 calendar day when enabled and logged into an active VIP account.
  static Future<void> autoClaim() async {
    if (_isClaiming || !Pref.autoVipExpAdd || !Accounts.main.isLogin) {
      return;
    }
    final mid = Accounts.main.mid;
    final today = todayKey();
    if (Pref.getLastVipExpAddDate(mid) == today) {
      return;
    }

    _isClaiming = true;
    try {
      int? vipStatus;
      final cached = Pref.userInfoCache;
      if (cached != null && cached.mid == mid) {
        vipStatus = cached.vipStatus;
      } else {
        final infoRes = await UserHttp.userInfo();
        if (infoRes case Success<UserInfoData>(:final response)) {
          vipStatus = response.vipStatus;
          if (response != cached) {
            await GStorage.userInfo.put('userInfoCache', response);
          }
        } else {
          return;
        }
      }

      if ((vipStatus ?? 0) <= 0) {
        return;
      }

      final res = await UserHttp.vipExpAdd();
      switch (res) {
        case Success():
          await Pref.setLastVipExpAddDate(mid, today);
          SmartDialog.showToast('已自动领取今日大会员经验');
        case Error(:final code, :final errMsg)
            when isAlreadyClaimedError(code, errMsg):
          await Pref.setLastVipExpAddDate(mid, today);
        default:
          break;
      }
    } finally {
      _isClaiming = false;
    }
  }
}
