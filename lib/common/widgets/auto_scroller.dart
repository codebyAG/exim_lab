import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

/// Scrolls [controller] at a steady [pixelsPerSecond], one step per frame.
///
/// A `Timer` is not aligned with frames and visibly stutters. The ticker also
/// stops by itself while this screen is covered by another one.
class AutoScroller extends StatefulWidget {
  final ScrollController controller;
  final double pixelsPerSecond;
  final Widget child;

  const AutoScroller({
    super.key,
    required this.controller,
    required this.pixelsPerSecond,
    required this.child,
  });

  @override
  State<AutoScroller> createState() => _AutoScrollerState();
}

class _AutoScrollerState extends State<AutoScroller>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  Duration _last = Duration.zero;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_onTick)..start();
  }

  void _onTick(Duration elapsed) {
    // Capped so a stalled frame doesn't turn into a jump.
    final seconds = ((elapsed - _last).inMicroseconds / 1e6).clamp(0.0, 0.05);
    _last = elapsed;
    if (!widget.controller.hasClients) return;
    final position = widget.controller.position;
    if (!position.hasContentDimensions) return;

    final next = position.pixels + widget.pixelsPerSecond * seconds;
    widget.controller.jumpTo(
      position.pixels >= position.maxScrollExtent ? 0 : next,
    );
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(child: widget.child);
}
