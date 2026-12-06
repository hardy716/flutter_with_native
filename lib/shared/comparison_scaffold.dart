import 'package:material_ui/material_ui.dart';

import 'measurement.dart';

/// 비교 대상 구현 하나.
class ComparisonEntry {
  ComparisonEntry({
    required this.label,
    required this.approach,
    required this.run,
    this.note,
  });

  /// 구현체가 밝히는 방식 이름 (예: 'MethodChannel').
  final String label;

  /// Bottom-up / Top-down / MethodChannel 중 어디에 속하는지.
  final ApproachKind approach;

  /// 한 번 실행하고 사람이 읽을 결과 문자열을 돌려준다.
  final Future<String> Function() run;

  /// 이 구현에서 특별히 짚을 점.
  final String? note;

  String? result;
  String? error;
  LatencyStats? stats;
  bool busy = false;
}

enum ApproachKind {
  methodChannel('MethodChannel', '메시지 전달'),
  bottomUp('Bottom-up', 'JNIgen / FFIgen'),
  topDown('Top-down', 'Pigeon Native Interop');

  const ApproachKind(this.title, this.subtitle);
  final String title;
  final String subtitle;
}

/// 여러 구현을 같은 조건으로 실행하고 결과를 나란히 보여주는 공통 화면.
class ComparisonScaffold extends StatefulWidget {
  const ComparisonScaffold({
    super.key,
    required this.title,
    required this.description,
    required this.entries,
  });

  final String title;
  final String description;
  final List<ComparisonEntry> entries;

  @override
  State<ComparisonScaffold> createState() => _ComparisonScaffoldState();
}

class _ComparisonScaffoldState extends State<ComparisonScaffold> {
  bool _benchmarking = false;

  Future<void> _runAll() async {
    for (final entry in widget.entries) {
      setState(() {
        entry.busy = true;
        entry.error = null;
      });
      try {
        final value = await entry.run();
        setState(() => entry.result = value);
      } catch (e) {
        setState(() {
          entry.result = null;
          entry.error = e.toString();
        });
      } finally {
        setState(() => entry.busy = false);
      }
    }
  }

  Future<void> _benchmarkAll() async {
    setState(() => _benchmarking = true);
    for (final entry in widget.entries) {
      setState(() => entry.busy = true);
      try {
        final stats = await measure(() async => entry.run());
        setState(() => entry.stats = stats);
      } catch (e) {
        setState(() => entry.error = e.toString());
      } finally {
        setState(() => entry.busy = false);
      }
    }
    setState(() => _benchmarking = false);
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _runAll());
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(widget.description, style: theme.textTheme.bodyMedium),
          const SizedBox(height: 16),
          Row(
            spacing: 8,
            children: [
              FilledButton.icon(
                onPressed: _benchmarking ? null : _runAll,
                icon: const Icon(Icons.play_arrow),
                label: const Text('한 번 실행'),
              ),
              OutlinedButton.icon(
                onPressed: _benchmarking ? null : _benchmarkAll,
                icon: const Icon(Icons.speed),
                label: const Text('200회 측정'),
              ),
            ],
          ),
          const SizedBox(height: 16),
          for (final entry in widget.entries) ...[
            _EntryCard(entry: entry),
            const SizedBox(height: 12),
          ],
          const SizedBox(height: 8),
          Text(
            '측정값은 이 기기와 이 빌드 모드에서의 관측값입니다. '
            '다른 환경에 그대로 적용되는 배율이 아닙니다.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.outline,
            ),
          ),
        ],
      ),
    );
  }
}

class _EntryCard extends StatelessWidget {
  const _EntryCard({required this.entry});

  final ComparisonEntry entry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(entry.label, style: theme.textTheme.titleMedium),
                ),
                Chip(
                  label: Text(entry.approach.title),
                  visualDensity: VisualDensity.compact,
                ),
              ],
            ),
            Text(
              entry.approach.subtitle,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.outline,
              ),
            ),
            const Divider(height: 24),
            if (entry.busy)
              const LinearProgressIndicator()
            else if (entry.error != null)
              Text(
                entry.error!,
                style: TextStyle(color: theme.colorScheme.error),
              )
            else
              Text(
                entry.result ?? '-',
                style: theme.textTheme.bodyLarge?.copyWith(
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            if (entry.stats != null) ...[
              const SizedBox(height: 8),
              Text(
                entry.stats!.summary,
                style: theme.textTheme.bodySmall?.copyWith(
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
            if (entry.note != null) ...[
              const SizedBox(height: 8),
              Text(
                entry.note!,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.outline,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
