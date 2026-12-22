import 'package:PiliPlus/http/sponsor_block.dart';
import 'package:PiliPlus/http/sponsor_block_api.dart';
import 'package:PiliPlus/models/common/sponsor_block/segment_type.dart';
import 'package:PiliPlus/models_new/sponsor_block/segment_item.dart';
import 'package:PiliPlus/models_new/sponsor_block/server_node.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('BiliFlashDrop hash prefix', () {
    test('computes expected 4-char sha256 prefix for example video', () {
      expect(SponsorBlock.videoIDHashPrefix('BV1bY4y1v7Mb'), '7520');
    });
  });

  group('SegmentType AIGC group compatibility', () {
    test('preserves original indices and appends aigc at the end', () {
      expect(SegmentType.sponsor.index, 0);
      expect(SegmentType.jumpscare.index, 11);
      expect(SegmentType.aigc.index, 12);
    });

    test('resolves aigc subcategories and formats labels', () {
      expect(SegmentType.tryFromCategory('aigc_voiceover'), SegmentType.aigc);
      expect(SegmentType.tryFromCategory('aigc_script'), SegmentType.aigc);
      expect(SegmentType.tryFromCategory('aigc_video'), SegmentType.aigc);
      expect(SegmentType.tryFromCategory('aigc_overall'), SegmentType.aigc);
      expect(SegmentType.tryFromCategory('aigc_unknown'), isNull);
      expect(SegmentType.tryFromCategory('future_category'), isNull);

      expect(
        SegmentType.formatCategoryTitle('aigc_voiceover'),
        'AIGC内容 · 配音',
      );
      expect(
        SegmentType.formatCategoryShortTitle('aigc_video'),
        'AIGC · 视频',
      );
      expect(SegmentType.aigc.submitCategory, 'aigc_overall');
      expect(SegmentType.sponsor.submitCategory, 'sponsor');
    });
  });

  group('SegmentItemModel parsing', () {
    test('normalizes 1-element segment array and numeric cid', () {
      final item = SegmentItemModel.fromJson({
        'cid': 564881041,
        'category': 'poi_highlight',
        'actionType': 'poi',
        'segment': [12.345],
        'UUID': 'u1',
        'videoDuration': 100,
        'votes': 3,
      });

      expect(item.cid, '564881041');
      expect(item.segment, [12345, 12345]);
      expect(item.videoDuration, 100000);
      expect(item.votes, 3);
    });
  });

  group('Hashed API response parsing', () {
    test('filters skipSegments by exact bvid and cid', () {
      final parsed = SponsorBlock.parseHashedSkipSegments(
        [
          {
            'videoID': 'BV0000000000',
            'segments': [
              {
                'cid': '111',
                'category': 'sponsor',
                'actionType': 'skip',
                'segment': [1.0, 2.0],
                'UUID': 'other-video',
              },
            ],
          },
          {
            'videoID': 'BV1bY4y1v7Mb',
            'segments': [
              {
                'cid': '564881041',
                'category': 'sponsor',
                'actionType': 'skip',
                'segment': [18.913, 32.876],
                'UUID': 'match-p1',
              },
              {
                'cid': '999999999',
                'category': 'intro',
                'actionType': 'skip',
                'segment': [0, 5],
                'UUID': 'other-cid',
              },
              {
                'cid': '564881041',
                'category': 'aigc_overall',
                'actionType': 'full',
                'segment': [0, 0],
                'UUID': 'match-aigc',
              },
            ],
          },
        ],
        bvid: 'BV1bY4y1v7Mb',
        cid: 564881041,
      );

      expect(parsed, isNotNull);
      expect(parsed!.map((e) => e.uuid), ['match-p1', 'match-aigc']);
    });

    test('filters portVideo by exact bvID and cid', () {
      final data = [
        {
          'bvID': 'BV1bY4y1v7Mb',
          'cid': '123',
          'ytbID': 'wrong-cid',
        },
        {
          'bvID': 'BV1bY4y1v7Mb',
          'cid': 564881041,
          'ytbID': 'dQw4w9WgXcQ',
        },
      ];

      expect(
        SponsorBlock.parseHashedPortVideo(
          data,
          bvid: 'BV1bY4y1v7Mb',
          cid: 564881041,
        ),
        'dQw4w9WgXcQ',
      );
      expect(
        SponsorBlock.parseHashedPortVideo(
          data,
          bvid: 'BV1bY4y1v7Mb',
          cid: 999,
        ),
        isNull,
      );
    });
  });

  group('SponsorBlockServerNode parsing', () {
    test('parses valid servers.v4.json entries, normalizes and deduplicates', () {
      final nodes = SponsorBlockServerNode.parseServerList({
        'schemaVersion': 4,
        'servers': [
          {
            'url': 'https://bsb.prts.cc/',
            'role': 'primary',
            'region': 'SG',
            'mode': 'read-write',
            'ipStack': 'All',
            'owner': 'BilibiliSponsorBlock',
            'provider': {'name': 'Re:BilibiliSponsorBlock'},
          },
          {
            'url': 'https://bsb.prts.cc',
            'role': 'mirror',
          },
          {
            'url': 'ftp://invalid.example.com',
            'role': 'mirror',
          },
          {
            'url': 'https://bad.example.com?foo=bar',
            'role': 'mirror',
          },
          {
            'url': SponsorBlockApi.backupServer,
            'role': 'primary',
            'region': 'Cloudflare',
            'mode': 'read-write',
            'ipStack': 'All',
          },
        ],
      });

      expect(nodes.map((e) => e.url), [
        'https://bsb.prts.cc',
        'https://bsb.mugendaimewtype.com',
      ]);
      expect(nodes.first.displayMeta, '主节点 · SG · 可读写');
    });
  });
}
