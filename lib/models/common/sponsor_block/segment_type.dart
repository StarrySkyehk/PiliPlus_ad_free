// ignore_for_file: constant_identifier_names

import 'dart:ui';

import 'package:PiliPlus/models/common/sponsor_block/action_type.dart';

enum SegmentType {
  sponsor(
    '赞助/恰饭',
    '赞助',
    '付费推广、推荐和直接广告。不是自我推广或免费提及他们喜欢的商品/创作者/网站/产品。',
    Color(0xFF00d400),
    [
      ActionType.skip,
      ActionType.mute,
      ActionType.full,
    ],
  ),
  selfpromo(
    '无偿/自我推广',
    '推广',
    '类似于 “赞助广告” ，但无报酬或是自我推广。包括有关商品、捐赠的部分或合作者的信息。',
    Color(0xFFffff00),
    [
      ActionType.skip,
      ActionType.mute,
      ActionType.full,
    ],
  ),
  exclusive_access(
    '独家访问/抢先体验',
    '品牌合作',
    '仅用于对整个视频进行标记。适用于展示UP主免费或获得补贴后使用的产品、服务或场地的视频。',
    Color(0xFF008a5c),
    [ActionType.full],
  ),
  interaction(
    '三连/互动提醒',
    '三连提醒',
    '视频中间简短提醒观众来一键三连或关注。 如果片段较长，或是有具体内容，则应分类为自我推广。',
    Color(0xFFcc00ff),
    [
      ActionType.skip,
      ActionType.mute,
    ],
  ),
  poi_highlight(
    '精彩时刻/重点',
    '精彩时刻',
    '大部分人都在寻找的空降时间。类似于“封面在12:34”的评论。',
    Color(0xFFff1684),
    [ActionType.poi],
  ),
  intro(
    '过场/开场动画',
    '开场动画',
    '没有实际内容的间隔片段。可以是暂停、静态帧或重复动画。不适用于包含内容的过场。',
    Color(0xFF00ffff),
    [
      ActionType.skip,
      ActionType.mute,
    ],
  ),
  outro(
    '鸣谢/结束画面',
    '片尾',
    '致谢画面或片尾画面。不包含内容的结尾。',
    Color(0xFF0202ed),
    [
      ActionType.skip,
      ActionType.mute,
    ],
  ),
  preview(
    '回顾/概要',
    '预览',
    '展示此视频或同系列视频将出现的画面集锦，片段中所有内容都将在之后的正片中再次出现。',
    Color(0xFF008fd6),
    [
      ActionType.skip,
      ActionType.mute,
    ],
  ),
  padding(
    '填充内容/前黑/后黑',
    '填充内容',
    '搬运视频片头片尾的纯粹填充内容，如黑屏或无关画面，与视频主体内容无实际意义和关联。',
    Color(0xFF222222),
    [ActionType.skip],
  ),
  filler(
    '离题闲聊/玩笑',
    '离题',
    "仅作为填充内容或增添趣味而添加的离题片段，这些内容对理解视频的主要内容并非必需。这不包括提供背景信息或上下文的片段。这是一个非常激进的分类，适用于当你不想看'娱乐性'内容的时候。",
    Color(0xFF7300FF),
    [
      ActionType.skip,
      ActionType.mute,
    ],
  ),
  music_offtopic(
    '音乐:非音乐部分',
    '非音乐',
    '仅用于音乐视频。此分类只能用于音乐视频中未包括于其他分类的部分。',
    Color(0xFFff9900),
    [ActionType.skip],
  ),
  jumpscare(
    '惊吓片段',
    '惊吓',
    '突发大音量、跳脸、恐怖音效及意外惊吓。',
    Color(0xFFe53935),
    [ActionType.mute],
  ),
  aigc(
    'AIGC内容',
    'AIGC',
    '仅用于对整个视频进行标记。适用于配音、文案或画面由 AI 生成的视频，不用于标记视频中的片段。',
    Color(0xFF7c4dff),
    [ActionType.full],
  ),
  ;

  /// from https://github.com/BilibiliSponsorBlock/plugin/blob/master/public/_locales/zh_CN/messages.json
  final String title;
  final String shortTitle;
  final String description;
  final Color color;
  final List<ActionType> toActionType;

  const SegmentType(
    this.title,
    this.shortTitle,
    this.description,
    this.color,
    this.toActionType,
  );

  /// BiliFlashDrop `categoryGroups`: `aigc` sub-categories share the `aigc` setting.
  static const Map<String, String> _aigcSubTitles = {
    'voiceover': '配音',
    'script': '文案',
    'video': '视频',
    'overall': '整体',
  };

  /// Category identifier used when submitting or voting against the server.
  String get submitCategory => this == aigc ? 'aigc_overall' : name;

  /// Resolves a server category string (including grouped IDs like `aigc_voiceover`).
  /// Returns `null` for unknown categories so future server additions never crash.
  static SegmentType? tryFromCategory(String category) {
    if (category.startsWith('aigc_')) {
      final sub = category.substring(5);
      if (_aigcSubTitles.containsKey(sub)) {
        return aigc;
      }
      return null;
    }
    for (final value in values) {
      if (value.name == category) return value;
    }
    return null;
  }

  /// Formats full display name for a raw server category (e.g. `AIGC内容 · 配音`).
  static String formatCategoryTitle(String category) {
    final type = tryFromCategory(category);
    if (type == null) return category;
    if (type == aigc && category.startsWith('aigc_')) {
      final subTitle = _aigcSubTitles[category.substring(5)];
      if (subTitle != null) return '${type.title} · $subTitle';
    }
    return type.title;
  }

  /// Formats short display name for a raw server category (e.g. `AIGC · 配音`).
  static String formatCategoryShortTitle(String category) {
    final type = tryFromCategory(category);
    if (type == null) return category;
    if (type == aigc && category.startsWith('aigc_')) {
      final subTitle = _aigcSubTitles[category.substring(5)];
      if (subTitle != null) return '${type.shortTitle} · $subTitle';
    }
    return type.shortTitle;
  }
}

// List<SegmentType> _actionType2SegmentType(ActionType actionType) {
//   return switch (actionType) {
//     ActionType.skip => [
//         SegmentType.sponsor,
//         SegmentType.selfpromo,
//         SegmentType.interaction,
//         SegmentType.intro,
//         SegmentType.outro,
//         SegmentType.preview,
//         SegmentType.filler,
//       ],
//     ActionType.mute => [
//         SegmentType.sponsor,
//         SegmentType.selfpromo,
//         SegmentType.interaction,
//         SegmentType.intro,
//         SegmentType.outro,
//         SegmentType.preview,
//         SegmentType.music_offtopic,
//         SegmentType.filler,
//       ],
//     ActionType.full => [
//         SegmentType.sponsor,
//         SegmentType.selfpromo,
//         SegmentType.exclusive_access,
//       ],
//     ActionType.poi => [
//         SegmentType.poi_highlight,
//       ],
//   };
// }
