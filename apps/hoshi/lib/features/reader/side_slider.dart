import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/preferences/preferences.dart';
import '../../core/widgets/floating.dart';
import '../../core/widgets/motion.dart';
import 'reader_bars.dart';
import 'reader_controller.dart';

/// Goes through the pages along the edge, where a thumb is.
class SideSlider extends ConsumerWidget {
  const SideSlider(
    this.controller, {
    super.key,
    required this.visible,
    required this.left,
    required this.upwards,
  });

  final ReaderController controller;
  final bool visible;
  final bool left;

  /// Whether the first page is the lowest one.
  final bool upwards;

  static const _width = 46.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final style = Theme.of(context).textTheme.labelLarge;
    Widget number(int number) => SizedBox(
      height: 20,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text('$number', style: style),
        ),
      ),
    );
    return SafeArea(
      minimum: const EdgeInsets.all(12),
      child: Padding(
        // Between the bars.
        padding: const EdgeInsets.only(
          top: ReaderBars.upper + 12,
          bottom: ReaderBars.lower + 12,
        ),
        child: Align(
          alignment: Alignment(left ? -1 : 1, 0),
          child: AnimatedSlide(
            offset: Offset(
              visible
                  ? 0
                  : left
                  ? -1.6
                  : 1.6,
              0,
            ),
            duration: Motion.of(context, Motion.standard),
            curve: Motion.settle,
            child: ExcludeFocus(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 400),
                child: FloatingPanel(
                  radius: _width / 2,
                  opacity: ref.setting(Settings.barOpacity),
                  child: SizedBox(
                    width: _width,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: ListenableBuilder(
                        listenable: controller,
                        builder: (_, _) {
                          final ends = [
                            number(controller.page + 1),
                            number(controller.count),
                          ];
                          return Column(
                            children: [
                              upwards ? ends.last : ends.first,
                              Expanded(
                                child: RotatedBox(
                                  quarterTurns: upwards ? 3 : 1,
                                  // It takes all the room there is, so this
                                  // also says how wide it is.
                                  child: PagesSlider(controller),
                                ),
                              ),
                              upwards ? ends.first : ends.last,
                            ],
                          );
                        },
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Goes to any page of the chapter.
class PagesSlider extends StatelessWidget {
  const PagesSlider(this.controller, {super.key, this.label});

  final ReaderController controller;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final last = controller.count - 1;
    return Slider(
      value: controller.page.toDouble(),
      max: last < 1 ? 1 : last.toDouble(),
      divisions: last < 1 ? null : last,
      label: label,
      semanticFormatterCallback: (page) => 'Page ${page.round() + 1}',
      onChanged: last < 1 ? null : (page) => controller.jumpTo(page.round()),
    );
  }
}
