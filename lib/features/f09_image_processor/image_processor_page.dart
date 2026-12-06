import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../../shared/comparison_scaffold.dart';
import '../../shared/measurement.dart';
import 'image_processor.dart';
import 'method_channel/mc_image_processor.dart';
import 'native_interop/ni_image_processor.dart';

/// 기능 #9 — 네이티브 이미지 처리 (대용량 바이트 전달).
class ImageProcessorPage extends StatefulWidget {
  const ImageProcessorPage({super.key});

  static const String routeTitle = '#9 이미지 처리';

  @override
  State<ImageProcessorPage> createState() => _ImageProcessorPageState();
}

class _ImageProcessorPageState extends State<ImageProcessorPage> {
  /// 512 x 512 RGBA = 1MB.
  static final Uint8List _image = makeTestImage(512, 512);

  static const ImageProcessor _methodChannel = MethodChannelImageProcessor();
  late final SyncImageProcessor _pigeon = PigeonImageProcessor();

  static String _summarize(Uint8List out, LatencyStats stats) =>
      '${(out.lengthInBytes / 1024).toStringAsFixed(0)}KB 왕복\n'
      '${stats.summary}';

  @override
  Widget build(BuildContext context) {
    return ComparisonScaffold(
      title: ImageProcessorPage.routeTitle,
      description:
          '512x512 RGBA(1MB)를 네이티브에서 그레이스케일로 변환한다. '
          '입력 1MB가 들어가고 출력 1MB가 나온다. 앞선 기능들과 달리 '
          '데이터 양에 비례하는 비용이 드러난다.',
      entries: <ComparisonEntry>[
        ComparisonEntry(
          label: _methodChannel.label,
          approach: ApproachKind.methodChannel,
          note: 'StandardMessageCodec이 바이트를 typed data 블록으로 감싸 '
              '엔진 큐를 거친다.',
          run: () async {
            final stats = await measure(
              () async => _methodChannel.grayscale(_image),
              iterations: 20,
              warmup: 3,
            );
            return _summarize(await _methodChannel.grayscale(_image), stats);
          },
        ),
        ComparisonEntry(
          label: '${_pigeon.label} (동기)',
          approach: ApproachKind.topDown,
          note: 'Uint8List는 버퍼 인코딩 없이 직접 경계를 넘는다. '
              '다만 호출한 isolate를 그동안 막는다.',
          run: () async {
            final stats = await measure(
              () async => _pigeon.grayscaleSync(_image),
              iterations: 20,
              warmup: 3,
            );
            return _summarize(_pigeon.grayscaleSync(_image), stats);
          },
        ),
        ComparisonEntry(
          label: '${_pigeon.label} (Background Isolate)',
          approach: ApproachKind.topDown,
          note: 'Isolate.run 안에서 직접 호출한다. MethodChannel이라면 '
              'RootIsolateToken을 넘겨 BackgroundIsolateBinaryMessenger를 '
              '초기화해야 하는 자리다.',
          run: () async {
            final stats = await measure(
              () async => grayscaleInBackground(_image),
              iterations: 10,
              warmup: 2,
            );
            return _summarize(await grayscaleInBackground(_image), stats);
          },
        ),
      ],
    );
  }
}
