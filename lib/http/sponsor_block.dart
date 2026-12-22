import 'dart:convert' show jsonDecode, jsonEncode, utf8;

import 'package:PiliPlus/build_config.dart';
import 'package:PiliPlus/common/constants.dart';
import 'package:PiliPlus/http/init.dart';
import 'package:PiliPlus/http/loading_state.dart';
import 'package:PiliPlus/http/sponsor_block_api.dart';
import 'package:PiliPlus/models/common/sponsor_block/post_segment_model.dart';
import 'package:PiliPlus/models/common/sponsor_block/segment_type.dart';
import 'package:PiliPlus/models_new/sponsor_block/segment_item.dart';
import 'package:PiliPlus/models_new/sponsor_block/server_node.dart';
import 'package:PiliPlus/models_new/sponsor_block/user_info.dart';
import 'package:PiliPlus/utils/accounts/account.dart' show NoAccount;
import 'package:PiliPlus/utils/storage_pref.dart';
import 'package:crypto/crypto.dart' show sha256;
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show kDebugMode;

/// Adapted for BiliFlashDrop (https://github.com/BilibiliSponsorBlock/plugin)
/// and BilibiliSponsorBlock Go Server API.
abstract final class SponsorBlock {
  static String get _blockServer =>
      SponsorBlockServerNode.normalizeUrl(Pref.blockServer);

  static final Set<String> _knownOfficialServers = {
    SponsorBlockApi.server,
    SponsorBlockApi.backupServer,
  };

  static final _options = Options(
    followRedirects: true,
    extra: const {'account': NoAccount()},
    headers: kDebugMode
        ? null
        : {
            'origin': Constants.appName,
            'x-ext-version': BuildConfig.versionName,
          },
    validateStatus: (status) => true,
  );

  /// Computes the 4-character SHA-256 hex prefix of a BVID for privacy-preserving
  /// hash-prefix queries (`/api/skipSegments/{prefix}`, `/api/portVideo/{prefix}`).
  static String videoIDHashPrefix(String bvid) =>
      sha256.convert(utf8.encode(bvid)).toString().substring(0, 4);

  /// Candidate servers for read requests. Only fails over across official nodes
  /// when the configured server is an official node (respecting custom servers).
  static List<String> _readCandidates({String? server}) {
    if (server != null) {
      return [SponsorBlockServerNode.normalizeUrl(server)];
    }
    final primary = _blockServer;
    final candidates = <String>[primary];
    if (_knownOfficialServers.contains(primary)) {
      for (final fallback in _knownOfficialServers) {
        if (fallback != primary) {
          candidates.add(fallback);
        }
      }
    }
    return candidates;
  }

  static bool _isRetryableError(Response res) {
    final code = res.statusCode;
    return code == null || code == -1 || code >= 500;
  }

  static Error _getErrMsg(Response res) {
    String statusMessage = switch (res.statusCode) {
      200 => '意料之外的响应',
      400 => '参数错误',
      403 => '被自动审核机制拒绝',
      404 => '未找到数据',
      409 => '重复提交',
      429 => '提交太快（触发速率控制）',
      500 => '服务器无法获取信息',
      -1 => res.data is Map ? res.data['message'].toString() : '${res.data}',
      _ => res.statusMessage ?? res.statusCode.toString(),
    };
    if (res.statusCode != null && res.statusCode != -1) {
      final data = res.data;
      if (res.statusCode == 200 ||
          (data is String && data.isNotEmpty && data.length < 200)) {
        statusMessage = '$statusMessage：$data';
      }
    }
    return Error(statusMessage, code: res.statusCode);
  }

  static String _api(String server, String api) => '$server/api/$api';

  static Future<Response> _get(
    String api, {
    Map<String, dynamic>? queryParameters,
    String? server,
    bool allowFallback = false,
  }) async {
    final candidates = allowFallback
        ? _readCandidates(server: server)
        : [
            server != null
                ? SponsorBlockServerNode.normalizeUrl(server)
                : _blockServer,
          ];
    late Response lastRes;
    for (final candidate in candidates) {
      lastRes = await Request().get(
        _api(candidate, api),
        queryParameters: queryParameters,
        options: _options,
      );
      if (!_isRetryableError(lastRes)) {
        return lastRes;
      }
    }
    return lastRes;
  }

  static Future<Response> _post(
    String api, {
    Object? data,
    Map<String, dynamic>? queryParameters,
  }) => Request().post(
    _api(_blockServer, api),
    data: data,
    queryParameters: queryParameters,
    options: _options,
  );

  /// Filters hash-prefix `/api/skipSegments/{hash}` response for a specific
  /// `(bvid, cid)`. Exposed for unit testing.
  static List<SegmentItemModel>? parseHashedSkipSegments(
    dynamic data, {
    required String bvid,
    required int cid,
  }) {
    if (data is! List) return null;
    final cidStr = cid.toString();
    final matched = <SegmentItemModel>[];
    for (final entry in data) {
      if (entry is Map && entry['videoID'] == bvid) {
        final rawSegments = entry['segments'];
        if (rawSegments is List) {
          for (final item in rawSegments) {
            if (item is Map<String, dynamic>) {
              final seg = SegmentItemModel.fromJson(item);
              if (seg.cid == null || seg.cid!.isEmpty || seg.cid == cidStr) {
                matched.add(seg);
              }
            }
          }
        }
        break;
      }
    }
    return matched;
  }

  /// Filters hash-prefix `/api/portVideo/{hash}` response for a specific
  /// `(bvid, cid)`. Exposed for unit testing.
  static String? parseHashedPortVideo(
    dynamic data, {
    required String bvid,
    required int cid,
  }) {
    if (data is! List) return null;
    final cidStr = cid.toString();
    for (final entry in data) {
      if (entry is Map &&
          entry['bvID'] == bvid &&
          entry['cid']?.toString() == cidStr) {
        final ytbId = entry['ytbID'];
        if (ytbId is String && ytbId.isNotEmpty) {
          return ytbId;
        }
      }
    }
    return null;
  }

  /// Fetches segments using BiliFlashDrop's privacy-preserving hash-prefix API.
  static Future<LoadingState<List<SegmentItemModel>>> getSkipSegments({
    required String bvid,
    required int cid,
  }) async {
    final prefix = videoIDHashPrefix(bvid);
    final res = await _get(
      '${SponsorBlockApi.skipSegments}/$prefix',
      allowFallback: true,
    );

    if (res.statusCode == 200) {
      final parsed = parseHashedSkipSegments(res.data, bvid: bvid, cid: cid);
      if (parsed != null) {
        return parsed.isEmpty
            ? const Error('未找到数据', code: 404)
            : Success(parsed);
      }
    }
    return _getErrMsg(res);
  }

  static Future<LoadingState<void>> voteOnSponsorTime({
    required String uuid,
    int? type,
    SegmentType? category,
  }) async {
    assert((type == null) != (category == null));
    final res = await _post(
      SponsorBlockApi.voteOnSponsorTime,
      queryParameters: {
        'UUID': uuid,
        'type': ?type,
        'category': ?category?.submitCategory,
        'userID': Pref.blockUserID,
      },
    );
    return res.statusCode == 200 ? const Success(null) : _getErrMsg(res);
  }

  static Future<LoadingState<void>> viewedVideoSponsorTime(String uuid) async {
    final res = await _post(
      SponsorBlockApi.viewedVideoSponsorTime,
      data: {'UUID': uuid},
    );
    return res.statusCode == 200 ? const Success(null) : _getErrMsg(res);
  }

  static Future<LoadingState<void>> ready({String? server}) async {
    final res = await _get(
      SponsorBlockApi.ready,
      server: server,
      allowFallback: server == null,
    );
    if (res.statusCode == 200) {
      return const Success(null);
    }
    return _getErrMsg(res);
  }

  /// Fetches the official BiliFlashDrop node list (`servers.v4.json`).
  static Future<LoadingState<List<SponsorBlockServerNode>>>
  fetchServerList() async {
    final res = await Request().get(
      SponsorBlockApi.serversUrl,
      options: _options,
    );
    if (res.statusCode == 200) {
      final data = res.data is String ? jsonDecode(res.data) : res.data;
      final nodes = SponsorBlockServerNode.parseServerList(data);
      if (nodes.isNotEmpty) {
        _knownOfficialServers
          ..clear()
          ..addAll(nodes.map((e) => e.url));
        return Success(nodes);
      }
    }
    return _getErrMsg(res);
  }

  static Future<LoadingState<UserInfo>> userInfo(
    List<String> query, {
    String? userId,
  }) async {
    final res = await _get(
      SponsorBlockApi.userInfo,
      queryParameters: {
        'userID': userId ?? Pref.blockUserID,
        'values': jsonEncode(query),
      },
      allowFallback: true,
    );
    if (res.statusCode == 200) {
      return Success(UserInfo.fromJson(res.data));
    }
    return _getErrMsg(res);
  }

  static Future<LoadingState<List<SegmentItemModel>>> postSkipSegments({
    required String bvid,
    required int cid,
    required double videoDuration,
    required List<PostSegmentModel> segments,
  }) async {
    final res = await _post(
      SponsorBlockApi.skipSegments,
      data: {
        'videoID': bvid,
        'cid': cid.toString(),
        'userID': Pref.blockUserID,
        'userAgent': kDebugMode
            ? Constants.userAgent
            : '${Constants.appName}/${BuildConfig.versionName}',
        'videoDuration': videoDuration,
        'segments': segments
            .map(
              (item) => {
                'segment': [item.segment.first, item.segment.second],
                'category': item.category.submitCategory,
                'actionType': item.actionType.name,
              },
            )
            .toList(),
      },
    );

    if (res.statusCode == 200) {
      if (res.data case final List list) {
        return Success(
          list
              .whereType<Map<String, dynamic>>()
              .map(SegmentItemModel.fromJson)
              .toList(),
        );
      }
    }
    return _getErrMsg(res);
  }

  /// Queries ported YouTube video binding using hash-prefix privacy API
  /// (`GET /api/portVideo/{hash}`).
  static Future<LoadingState<String>> getPortVideo({
    required String bvid,
    required int cid,
  }) async {
    final prefix = videoIDHashPrefix(bvid);
    final res = await _get(
      '${SponsorBlockApi.portVideo}/$prefix',
      allowFallback: true,
    );

    if (res.statusCode == 200) {
      final ytbId = parseHashedPortVideo(res.data, bvid: bvid, cid: cid);
      if (ytbId != null) {
        return Success(ytbId);
      }
      return const Error('未找到数据', code: 404);
    }
    return _getErrMsg(res);
  }

  static Future<LoadingState<String>> postPortVideo({
    required String bvid,
    required int cid,
    required String ytbId,
    required int videoDuration,
  }) async {
    final res = await _post(
      SponsorBlockApi.portVideo,
      data: {
        'bvID': bvid,
        'cid': cid.toString(),
        'ytbID': ytbId,
        'userID': Pref.blockUserID,
        'biliDuration': videoDuration,
      },
    );

    if (res.statusCode == 200) {
      if (res.data case final Map<String, dynamic> data) {
        if (data['UUID'] case String uuid) {
          return Success(uuid);
        }
      }
    }
    return _getErrMsg(res);
  }
}
