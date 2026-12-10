// Patch: the iOS loupe shown while a selection handle or the caret
// is dragged. See PATCHES.md, patch 3.
import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Magnifies [caret] in a lens that floats above it, clear of the finger,
/// as iOS does.
///
/// It draws in the nearest [Overlay], above the editor and its handles, so the
/// lens is never clipped by a scroll view and shows the selection, the caret
/// and the handle magnified.
class IOSLoupe extends StatefulWidget {
  const IOSLoupe({
    super.key,
    required this.caret,
    this.extraLift = 0,
  });

  /// The caret at the dragged edge, in global coordinates.
  final Rect caret;

  /// More room between the caret's line and the lens, for a finger that sits
  /// above the line (the start handle's knob is drawn above it).
  final double extraLift;

  static const Size size = Size(96, 64);
  static const double magnification = 1.25;

  /// Between the top of the caret's line and the bottom of the lens.
  static const double gap = 24;

  /// Kept between the lens and the edges of the overlay.
  static const double margin = 8;

  @override
  State<IOSLoupe> createState() => _IOSLoupeState();
}

class _IOSLoupeState extends State<IOSLoupe>
    with SingleTickerProviderStateMixin {
  final _portal = OverlayPortalController();
  late final AnimationController _fade = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 120),
  )..forward();

  @override
  void initState() {
    super.initState();
    _portal.show();
  }

  @override
  void dispose() {
    _fade.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return OverlayPortal(
      controller: _portal,
      overlayChildBuilder: _buildLens,
      child: const SizedBox.shrink(),
    );
  }

  Widget _buildLens(BuildContext context) {
    final overlay = Overlay.of(context).context.findRenderObject();
    if (overlay is! RenderBox || !overlay.hasSize) {
      return const SizedBox.shrink();
    }
    final caret = widget.caret.shift(-overlay.localToGlobal(Offset.zero));
    final lens = _lensRect(
      caret,
      overlay.size,
      MediaQuery.paddingOf(context).top,
    );
    final dark = Theme.of(context).brightness == Brightness.dark;

    return IgnorePointer(
      child: Stack(
        fit: StackFit.expand,
        children: [
          // The focal point is measured from where the lens is on this frame,
          // not where it is heading, so the caret stays centred mid-glide.
          TweenAnimationBuilder<Rect?>(
            tween: RectTween(end: lens),
            duration: const Duration(milliseconds: 60),
            builder: (_, rect, __) => Positioned.fromRect(
              rect: rect ?? lens,
              child: AnimatedBuilder(
                animation: _fade,
                builder: (_, __) => RawMagnifier(
                  size: IOSLoupe.size,
                  magnificationScale: IOSLoupe.magnification,
                  focalPointOffset: caret.center - (rect ?? lens).center,
                  decoration: MagnifierDecoration(
                    opacity: _fade.value,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(
                        IOSLoupe.size.height / 2,
                      ),
                      side: BorderSide(
                        color: dark
                            ? const Color(0x40FFFFFF)
                            : const Color(0x24000000),
                        width: 0.5,
                      ),
                    ),
                    shadows: const [
                      BoxShadow(
                        color: Color(0x33000000),
                        blurRadius: 16,
                        blurStyle: BlurStyle.outer,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Centred over the caret and [IOSLoupe.gap] above its line, kept inside
  /// the overlay; below the status bar it may cover the line rather than leave
  /// the screen.
  Rect _lensRect(Rect caret, Size overlay, double topInset) {
    const size = IOSLoupe.size;
    const margin = IOSLoupe.margin;
    final left = (caret.center.dx - size.width / 2)
        .clamp(
          margin,
          math.max(margin, overlay.width - margin - size.width),
        )
        .toDouble();
    final top = math.max(
      topInset + margin,
      caret.top - IOSLoupe.gap - widget.extraLift - size.height,
    );
    return Offset(left, top) & size;
  }
}
