import 'package:flutter/widgets.dart';

import '../../theme/mono_tokens.dart';
import 'tv_unified_layout.dart';

/// One quiet line under a page heading: what is on the page may not be all
/// there is. The kijklijst says it when a server was out of reach, Zoeken when
/// an answer stayed incomplete.
///
/// Amber on purpose: `accentAlt` is the app's reserved second accent, which
/// hoofdstuk 8.2 allows for exactly this, a status worth noticing that is not
/// an error. Red here would say the page failed, and it did not. No focus
/// stop: there is nothing to do with it, and it leaves with the next answer.
class TvCoverageNotice extends StatelessWidget {
  const TvCoverageNotice({super.key, required this.text, required this.scale, required this.padding});

  final String text;
  final double scale;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final tk = tokens(context);
    return Padding(
      padding: padding,
      child: Row(
        children: [
          Container(
            width: TvCatalogLayout.badgeDotSize * scale,
            height: TvCatalogLayout.badgeDotSize * scale,
            decoration: BoxDecoration(color: tk.accentAlt, shape: BoxShape.circle),
          ),
          SizedBox(width: TvCatalogLayout.railIconGap * scale),
          Expanded(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: TvCatalogLayout.cardMetaFontSize * scale,
                color: tk.text.withValues(alpha: TvCatalogLayout.inkSecondary),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
