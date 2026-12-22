import 'package:PiliPlus/models/common/sponsor_block/segment_type.dart';
import 'package:PiliPlus/models/common/sponsor_block/skip_type.dart';
import 'package:PiliPlus/models_new/sponsor_block/segment_item.dart';
import 'package:PiliPlus/pages/sponsor_block/block_mixin.dart';
import 'package:PiliPlus/utils/storage_pref.dart';

class SegmentModel implements Comparable<SegmentModel> {
  SegmentModel({
    required this.uuid,
    required this.segmentType,
    String? rawCategory,
    required this.segment,
    required this.skipType,
  }) : rawCategory = rawCategory ?? segmentType.name;

  final String uuid;
  final SegmentType segmentType;
  final String rawCategory;
  final (int, int) segment;
  final SkipType skipType;
  bool hasSkipped = false;

  String get title => SegmentType.formatCategoryTitle(rawCategory);
  String get shortTitle => SegmentType.formatCategoryShortTitle(rawCategory);

  static SegmentModel? tryFromItemModel(
    SegmentItemModel model,
    BlockConfigMixin? config,
  ) {
    final segmentType = SegmentType.tryFromCategory(model.category);
    if (segmentType == null || model.segment.isEmpty) return null;
    final start = model.segment[0];
    final end = model.segment.length > 1 ? model.segment[1] : start;
    if (end < start) return null;
    final segment = (start, end);
    final isFull =
        model.actionType == 'full' || segmentType == SegmentType.aigc;
    SkipType skipType;
    if (config != null) {
      skipType = config.blockSettings[segmentType.index].second;
      if (skipType != SkipType.showOnly &&
          (isFull || segment.isEq || segment.length < config.blockLimit)) {
        skipType = SkipType.showOnly;
      }
    } else {
      skipType = isFull ? SkipType.showOnly : Pref.pgcSkipType;
    }

    return SegmentModel(
      uuid: model.uuid,
      segmentType: segmentType,
      rawCategory: model.category,
      segment: segment,
      skipType: skipType,
    );
  }

  factory SegmentModel.fromItemModel(
    SegmentItemModel model,
    BlockConfigMixin? config,
  ) {
    final parsed = tryFromItemModel(model, config);
    if (parsed == null) {
      throw ArgumentError('Unsupported segment category: ${model.category}');
    }
    return parsed;
  }

  @override
  int compareTo(SegmentModel other) => segment.$1.compareTo(other.segment.$1);
}

extension IntRecordExt on (int, int) {
  bool get isEq => $1 == $2;
  int get length => $2 - $1;
  bool contains(num other) => $1 <= other && other < $2;
}
