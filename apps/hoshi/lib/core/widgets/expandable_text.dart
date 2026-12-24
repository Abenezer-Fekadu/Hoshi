import 'package:material_ui/material_ui.dart';

import 'motion.dart';

/// The first lines, and the rest after a tap.
class ExpandableText extends StatefulWidget {
  const ExpandableText(this.text, {super.key});

  final String text;

  @override
  State<ExpandableText> createState() => _ExpandableTextState();
}

class _ExpandableTextState extends State<ExpandableText> {
  static const _lines = 4;

  var _open = false;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.bodyLarge;
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 680),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final painter = TextPainter(
            text: TextSpan(text: widget.text, style: style),
            textDirection: Directionality.of(context),
            textScaler: MediaQuery.textScalerOf(context),
            maxLines: _lines,
          )..layout(maxWidth: constraints.maxWidth);
          final long = painter.didExceedMaxLines;
          painter.dispose();
          return AnimatedSize(
            duration: Motion.of(context, Motion.standard),
            curve: Motion.settle,
            alignment: Alignment.topCenter,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.text,
                  style: style,
                  maxLines: _open ? null : _lines,
                  overflow: _open ? null : TextOverflow.ellipsis,
                ),
                if (long)
                  TextButton(
                    style: TextButton.styleFrom(padding: EdgeInsets.zero),
                    onPressed: () => setState(() => _open = !_open),
                    child: Text(_open ? 'Show less' : 'Show more'),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}
