import 'dart:math' as math;

import 'package:appflowy_editor/src/editor/util/platform_extension.dart';
import 'package:appflowy_editor/src/render/selection/mobile_basic_handle.dart';
import 'package:flutter/material.dart';

// Patch: Apple's minimum touch target, for the iOS selection handles.
const double _kMinIOSTouchTarget = 44.0;

class MobileSelectionHandle extends StatelessWidget {
  const MobileSelectionHandle({
    super.key,
    required this.layerLink,
    required this.rect,
    this.handleType = HandleType.none,
    this.handleColor = Colors.black,
    this.handleBallWidth = 6.0,
    this.handleWidth = 2.0,
    this.enableHapticFeedbackOnAndroid = true,
  });

  final Rect rect;
  final LayerLink layerLink;
  final HandleType handleType;
  final Color handleColor;
  final double handleWidth;
  final double handleBallWidth;
  final bool enableHapticFeedbackOnAndroid;

  @override
  Widget build(BuildContext context) {
    assert(handleType != HandleType.collapsed);

    var adjustedRect = rect;
    if (handleType != HandleType.none) {
      if (PlatformExtension.isIOSTarget) {
        // on iOS, the cursor will still be visible if the selection is not collapsed.
        // So, adding a threshold padding to avoid row overflow.
        const threshold = 0.25;
        adjustedRect = Rect.fromLTWH(
          rect.left - 2 * (handleWidth + threshold),
          rect.top - handleBallWidth,
          rect.width + 4 * (handleWidth + threshold),
          rect.height + 2 * handleBallWidth,
        );
      } else if (PlatformExtension.isAndroidTarget) {
        // on Android, normally the cursor will be hidden if the selection is not collapsed.
        // Extend the click area to make it easier to click.
        adjustedRect = Rect.fromLTWH(
          rect.left - 2 * (handleBallWidth),
          rect.top,
          rect.width + 4 * (handleBallWidth),
          // Enable clicking in the handle area outside the stack.
          // https://github.com/flutter/flutter/issues/75747
          rect.height + 2 * handleBallWidth,
        );
      }
    }

    if (handleType != HandleType.none && PlatformExtension.isIOSTarget) {
      return _buildIOSHandle(adjustedRect);
    }

    return Positioned.fromRect(
      rect: adjustedRect,
      child: CompositedTransformFollower(
        link: layerLink,
        offset: adjustedRect.topLeft,
        showWhenUnlinked: false,
        child: DragHandle(
          handleType: handleType,
          handleColor: handleColor,
          handleHeight: adjustedRect.height,
          handleWidth: handleWidth,
          handleBallWidth: handleBallWidth,
        ),
      ),
    );
  }

  /// Patch: lays the handle out in a touch target of at least 44x44
  /// centred on the drawn bar, which stays exactly where upstream draws it
  /// (one [handleWidth] outside [visualRect]). Upstream sized the target to
  /// the 8pt ball column alone.
  Widget _buildIOSHandle(Rect visualRect) {
    final barCenterX = handleType == HandleType.left
        ? visualRect.left - handleWidth + handleBallWidth / 2
        : visualRect.right + handleWidth - handleBallWidth / 2;
    final touchRect = Rect.fromCenter(
      center: Offset(barCenterX, visualRect.center.dy),
      width: math.max(_kMinIOSTouchTarget, handleBallWidth),
      height: math.max(_kMinIOSTouchTarget, visualRect.height),
    );
    final edgeX = handleType == HandleType.left ? rect.left : rect.right;

    return Positioned.fromRect(
      rect: touchRect,
      child: CompositedTransformFollower(
        link: layerLink,
        offset: touchRect.topLeft,
        showWhenUnlinked: false,
        child: DragHandle(
          handleType: handleType,
          handleColor: handleColor,
          handleHeight: visualRect.height,
          handleWidth: handleWidth,
          handleBallWidth: handleBallWidth,
          touchAnchor: Offset(edgeX, rect.center.dy) - touchRect.topLeft,
        ),
      ),
    );
  }
}
