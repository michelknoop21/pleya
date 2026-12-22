import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../automation/automation_ids.dart';
import '../../../automation/automation_node.dart';
import '../../../i18n/strings.g.dart';
import '../../../widgets/app_icon.dart';

/// The source row of a title that has more than one ("Pleya Server · 2
/// bronnen"). A tap opens the source picker.
class DetailTechSource {
  const DetailTechSource({required this.label, required this.server, this.onTap});

  final String label;

  /// The server Play starts from, for automation.
  final String server;
  final VoidCallback? onTap;
}

/// Source, video, audio and subtitles of the item that plays next, as the
/// `.tech` table of D-01 (DEC-140; the source row since I2). A row with a tap
/// handler draws its value in white with a chevron; a row without one (a
/// single audio track) is plain text. Rows without a label are left out, and
/// no labels at all draws nothing.
class DetailTechTable extends StatelessWidget {
  const DetailTechTable({
    super.key,
    this.source,
    this.videoLabel,
    this.audioLabel,
    this.onAudioTap,
    this.subtitleLabel,
    this.onSubtitleTap,
    this.heading,
  });

  final DetailTechSource? source;
  final String? videoLabel;
  final String? audioLabel;
  final VoidCallback? onAudioTap;
  final String? subtitleLabel;
  final VoidCallback? onSubtitleTap;

  /// Names the episode the table describes on a season page.
  final String? heading;

  static const double _nameWidth = 124;
  static const double _nameGap = 12;
  static const TextStyle _nameStyle = TextStyle(fontSize: 15);

  @override
  Widget build(BuildContext context) {
    final names = [
      if (source != null) t.sourcePicker.source,
      if (videoLabel != null) t.fileInfo.video,
      if (audioLabel != null) t.fileInfo.audio,
      if (subtitleLabel != null) t.discover.techSubtitles,
    ];
    if (names.isEmpty) return const SizedBox.shrink();
    final onSurface = Theme.of(context).colorScheme.onSurface;
    final divider = Divider(height: 1, thickness: 1, color: onSurface.withValues(alpha: 0.08));
    final nameWidth = _nameColumn(context, names);
    return LayoutBuilder(
      builder: (context, constraints) {
        // Beside a name this wide a value has no room left: it goes under it.
        final column = nameWidth > constraints.maxWidth * 0.45 ? null : nameWidth;
        final rows = [
          if (source case final source?)
            AutomationNode(
              id: AutomationIds.mediaDetailSource,
              role: 'button',
              state: () => {'server': source.server},
              child: _TechRow(name: t.sourcePicker.source, value: source.label, nameWidth: column, onTap: source.onTap),
            ),
          if (videoLabel != null) _TechRow(name: t.fileInfo.video, value: videoLabel!, nameWidth: column),
          if (audioLabel != null)
            _TechRow(name: t.fileInfo.audio, value: audioLabel!, nameWidth: column, onTap: onAudioTap),
          if (subtitleLabel != null)
            _TechRow(name: t.discover.techSubtitles, value: subtitleLabel!, nameWidth: column, onTap: onSubtitleTap),
        ];
        return Column(
          crossAxisAlignment: .stretch,
          children: [
            if (heading != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(heading!, style: TextStyle(fontSize: 13, color: onSurface.withValues(alpha: 0.5))),
              ),
            for (var i = 0; i < rows.length; i++) ...[if (i > 0) divider, rows[i]],
          ],
        );
      },
    );
  }

  /// One width for every row, so the values line up: the mockup's column, or
  /// what the longest name needs in this language and at this text size.
  static double _nameColumn(BuildContext context, List<String> names) {
    final style = DefaultTextStyle.of(context).style.merge(_nameStyle);
    var width = _nameWidth;
    for (final name in names) {
      final painter = TextPainter(
        text: TextSpan(text: name, style: style),
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
        maxLines: 1,
      )..layout();
      if (painter.width + _nameGap > width) width = painter.width.ceilToDouble() + _nameGap;
      painter.dispose();
    }
    return width;
  }
}

class _TechRow extends StatelessWidget {
  const _TechRow({required this.name, required this.value, required this.nameWidth, this.onTap});

  final String name;
  final String value;

  /// Null puts the value under its name.
  final double? nameWidth;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final selectable = onTap != null;
    final onSurface = Theme.of(context).colorScheme.onSurface;
    final nameText = Text(name, style: DetailTechTable._nameStyle.copyWith(color: onSurface.withValues(alpha: 0.7)));
    final valueText = Text(
      value,
      style: TextStyle(fontSize: 15, fontWeight: selectable ? FontWeight.w700 : FontWeight.w500, color: onSurface),
    );
    // At least 44 pt high, the iOS minimum for a tap target.
    final row = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 44),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 11),
        child: Row(
          children: [
            if (nameWidth case final width?) ...[
              SizedBox(width: width, child: nameText),
              Expanded(child: valueText),
            ] else
              Expanded(
                child: Column(crossAxisAlignment: .start, children: [nameText, const SizedBox(height: 2), valueText]),
              ),
            if (selectable) AppIcon(Symbols.chevron_right_rounded, size: 18, color: onSurface.withValues(alpha: 0.5)),
          ],
        ),
      ),
    );
    if (!selectable) return row;
    return Semantics(
      button: true,
      child: InkWell(onTap: onTap, child: row),
    );
  }
}
