import 'package:material_ui/material_ui.dart';

/// The portal's "The FOC scheme has changed" banner (orders.js focAnnounce): the text scrolls, about 70 px a second; tapping opens the FOC page.
class FocMarquee extends StatefulWidget {
  const FocMarquee({super.key, required this.text, required this.onTap});
  final String text;
  final VoidCallback onTap;

  @override
  State<FocMarquee> createState() => _FocMarqueeState();
}

class _FocMarqueeState extends State<FocMarquee> with SingleTickerProviderStateMixin {
  static const _gap = 48.0, _speed = 70.0;
  static const _style = TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Color(0xFF7A4A00), height: 1.3);
  late final AnimationController _c = AnimationController(vsync: this);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final style = DefaultTextStyle.of(context).style.merge(_style);
    final painter = TextPainter(text: TextSpan(text: widget.text, style: style), textDirection: TextDirection.ltr, textScaler: MediaQuery.textScalerOf(context), maxLines: 1)..layout();
    final one = painter.width + _gap, height = painter.height;
    painter.dispose();
    final time = Duration(milliseconds: (one / _speed * 1000).round());
    if (_c.duration != time) {
      _c.duration = time;
      _c.repeat();
    }
    return Material(
      color: const Color(0xFFFFF3BF),
      shape: const Border(bottom: BorderSide(color: Color(0xFFF5C542))),
      child: InkWell(
        key: const Key('foc-banner'),
        onTap: widget.onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              decoration: BoxDecoration(color: const Color(0xFFE02424), borderRadius: BorderRadius.circular(4)),
              child: const Text('NEW', style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w800, letterSpacing: .5)),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: SizedBox(
                height: height,
                child: ClipRect(
                  child: LayoutBuilder(builder: (_, box) {
                    final copies = (box.maxWidth / one).ceil() + 1;
                    return OverflowBox(
                      alignment: Alignment.centerLeft,
                      maxWidth: double.infinity,
                      child: AnimatedBuilder(
                        animation: _c,
                        builder: (_, child) => Transform.translate(offset: Offset(-_c.value * one, 0), child: child),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          for (var i = 0; i < copies; i++) SizedBox(width: one, child: Text(widget.text, maxLines: 1, softWrap: false, style: style)),
                        ]),
                      ),
                    );
                  }),
                ),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}
