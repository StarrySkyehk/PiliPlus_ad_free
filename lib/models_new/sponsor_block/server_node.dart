import 'package:PiliPlus/http/sponsor_block_api.dart';

class SponsorBlockServerNode {
  final String url;
  final String role;
  final String region;
  final String mode;
  final String ipStack;
  final String owner;
  final String providerName;

  const SponsorBlockServerNode({
    required this.url,
    required this.role,
    this.region = '',
    this.mode = '',
    this.ipStack = '',
    this.owner = '',
    this.providerName = '',
  });

  bool get isPrimary => role == 'primary';

  String get roleLabel => isPrimary ? '主节点' : '镜像';

  String get modeLabel => switch (mode) {
    'read-write' => '可读写',
    'upstream-first' => '优先回源',
    'read-only' => '只读',
    _ => mode,
  };

  String get displayMeta {
    final parts = <String>[
      roleLabel,
      if (region.isNotEmpty) region,
      if (modeLabel.isNotEmpty) modeLabel,
      if (ipStack.isNotEmpty && ipStack != 'All') ipStack,
    ];
    return parts.join(' · ');
  }

  static const List<SponsorBlockServerNode> defaultNodes = [
    SponsorBlockServerNode(
      url: SponsorBlockApi.server,
      role: 'primary',
      region: 'SG',
      mode: 'read-write',
      ipStack: 'All',
      owner: 'BilibiliSponsorBlock',
      providerName: 'Re:BilibiliSponsorBlock',
    ),
    SponsorBlockServerNode(
      url: SponsorBlockApi.backupServer,
      role: 'primary',
      region: 'Cloudflare',
      mode: 'read-write',
      ipStack: 'All',
      owner: 'BilibiliSponsorBlock',
      providerName: 'Re:BilibiliSponsorBlock',
    ),
  ];

  static String normalizeUrl(String raw) =>
      raw.trim().replaceFirst(RegExp(r'/+$'), '');

  static bool isValidServerUrl(String url) {
    final uri = Uri.tryParse(url);
    if (uri == null || !uri.hasAuthority) return false;
    if (uri.scheme != 'https' && uri.scheme != 'http') return false;
    if (uri.userInfo.isNotEmpty || uri.hasQuery || uri.hasFragment) return false;
    return true;
  }

  static SponsorBlockServerNode? tryFromJson(Map<String, dynamic> json) {
    final rawUrl = json['url'];
    if (rawUrl is! String) return null;
    final url = normalizeUrl(rawUrl);
    if (!isValidServerUrl(url)) return null;

    final provider = json['provider'];
    final providerName = provider is Map && provider['name'] is String
        ? provider['name'] as String
        : '';

    return SponsorBlockServerNode(
      url: url,
      role: json['role'] is String ? json['role'] as String : 'mirror',
      region: json['region'] is String ? json['region'] as String : '',
      mode: json['mode'] is String ? json['mode'] as String : '',
      ipStack: json['ipStack'] is String ? json['ipStack'] as String : '',
      owner: json['owner'] is String ? json['owner'] as String : '',
      providerName: providerName,
    );
  }

  /// Parses BiliFlashDrop `servers.v4.json` format (and deduplicates by URL).
  static List<SponsorBlockServerNode> parseServerList(dynamic data) {
    if (data is! Map<String, dynamic>) return const [];
    final rawServers = data['servers'];
    if (rawServers is! List) return const [];

    final seen = <String>{};
    final result = <SponsorBlockServerNode>[];
    for (final entry in rawServers) {
      if (entry is Map<String, dynamic>) {
        final node = tryFromJson(entry);
        if (node != null && seen.add(node.url)) {
          result.add(node);
        }
      }
    }
    return result;
  }
}
