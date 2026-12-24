import 'package:flutter/material.dart';

/// SKY: the longest custom ID, as in hbb_common's is_valid_custom_id and our hbbs (is_valid_sky_id).
const int kSkyMinIdLength = 6;
const int kSkyMaxIdLength = 30;

const double kSkyIdMaxFontSize = 22;
const double kSkyIdMinFontSize = 16;

/// The largest font size, from [kSkyIdMaxFontSize] down to [kSkyIdMinFontSize], at which [text] fits on
/// one line of [maxWidth]. An ID that does not fit even at the smallest size wraps to more lines.
double skyIdFontSize(
    String text, double maxWidth, TextStyle style, TextScaler textScaler) {
  for (var size = kSkyIdMaxFontSize; size > kSkyIdMinFontSize; size -= 1) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style.copyWith(fontSize: size)),
      textDirection: TextDirection.ltr,
      textScaler: textScaler,
      maxLines: 1,
    )..layout();
    final width = painter.width;
    painter.dispose();
    if (width <= maxWidth) return size;
  }
  return kSkyIdMinFontSize;
}

/// SKY: this computer's ID, always shown whole: a smaller font first, then more lines.
class SkyIdField extends StatelessWidget {
  final TextEditingController controller;

  const SkyIdField({Key? key, required this.controller}) : super(key: key);

  // The room an EditableText keeps for its cursor (2 px wide + 1 px gap), rounded up.
  static const double _cursorRoom = 4;

  @override
  Widget build(BuildContext context) {
    // The style a TextField merges its own into.
    final theme = Theme.of(context);
    final base = (theme.useMaterial3
            ? theme.textTheme.bodyLarge
            : theme.textTheme.titleMedium) ??
        const TextStyle();
    return LayoutBuilder(
      builder: (context, constraints) =>
          ValueListenableBuilder<TextEditingValue>(
        valueListenable: controller,
        builder: (context, value, _) => TextField(
          controller: controller,
          readOnly: true,
          minLines: 1,
          maxLines: null,
          decoration: const InputDecoration(
            isDense: true,
            border: InputBorder.none,
            contentPadding: EdgeInsets.symmetric(vertical: 3),
          ),
          style: TextStyle(
            fontSize: skyIdFontSize(
                value.text,
                constraints.maxWidth - _cursorRoom,
                base,
                MediaQuery.textScalerOf(context)),
          ),
        ),
      ),
    );
  }
}
