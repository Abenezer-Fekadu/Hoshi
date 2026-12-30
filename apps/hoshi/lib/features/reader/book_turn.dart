import 'package:material_ui/material_ui.dart';

/// Makes a page of a [PageView] turn like one of a book: the pages lie still
/// on top of each other, and a fold moves across the screen.
///
/// The view itself puts its pages next to each other and moves them. Each one
/// is moved back by the same amount here, and only seen where its place is.
class BookTurn extends StatelessWidget {
  const BookTurn({
    super.key,
    required this.pages,
    required this.index,
    required this.leftwards,
    required this.child,
  });

  final PageController pages;

  /// Which page this is.
  final int index;

  /// Whether the next page is on the left, as in manga.
  final bool leftwards;
  final Widget child;

  static const _paper = Color(0xFFF1EDE4);

  /// How far this page is turned: 0 when it is open, 1 when it is gone, and -1
  /// when it is the next one, under the one that is open.
  double _turned() {
    if (!pages.hasClients || !pages.position.hasContentDimensions) return 0;
    return ((pages.page ?? index.toDouble()) - index).clamp(-1, 1);
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, space) => AnimatedBuilder(
      animation: pages,
      builder: (context, page) {
        final turned = _turned();
        final width = space.maxWidth;
        // Strongest halfway.
        final lifted = turned == 0
            ? 0.0
            : 4 * turned.abs() * (1 - turned.abs());
        // Where the fold is, seen from this page.
        final fold = leftwards == turned > 0
            ? Alignment.centerLeft
            : Alignment.centerRight;
        final away = fold == Alignment.centerLeft
            ? Alignment.centerRight
            : Alignment.centerLeft;
        return ClipRect(
          child: Stack(
            fit: StackFit.expand,
            children: [
              Transform.translate(
                offset: Offset(turned * width * (leftwards ? -1 : 1), 0),
                child: page,
              ),
              if (turned > 0)
                // The back of the part that is lifted already.
                Align(
                  alignment: fold,
                  child: IgnorePointer(
                    child: Container(
                      width: turned * width,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: fold,
                          end: away,
                          colors: [
                            Color.lerp(_paper, Colors.black, .3)!,
                            _paper,
                            Color.lerp(_paper, Colors.black, .06)!,
                          ],
                          stops: const [0, .3, 1],
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: .4 * lifted),
                            blurRadius: 24,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              if (turned < 0)
                // What the fold throws on the page below.
                Align(
                  alignment: fold,
                  child: IgnorePointer(
                    child: Container(
                      width: 56,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: fold,
                          end: away,
                          colors: [
                            Colors.black.withValues(alpha: .45 * lifted),
                            Colors.transparent,
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
      child: child,
    ),
  );
}
