import 'dart:math';

import 'package:appflowy_editor/appflowy_editor.dart';
import 'package:appflowy_editor/src/editor/editor_component/service/selection/mobile_selection_service.dart';
import 'package:appflowy_editor/src/editor/util/platform_extension.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

GlobalKey _leftHandleKey = GlobalKey();
GlobalKey _rightHandleKey = GlobalKey();
GlobalKey _collapsedHandleKey = GlobalKey();

enum HandleType {
  none,
  left,
  right,
  collapsed;

  MobileSelectionDragMode get dragMode {
    switch (this) {
      case HandleType.none:
        throw UnsupportedError('Unsupported handle type');
      case HandleType.left:
        return MobileSelectionDragMode.leftSelectionHandle;
      case HandleType.right:
        return MobileSelectionDragMode.rightSelectionHandle;
      case HandleType.collapsed:
        return MobileSelectionDragMode.cursor;
    }
  }

  CrossAxisAlignment get crossAxisAlignment {
    switch (this) {
      case HandleType.none:
        throw UnsupportedError('Unsupported handle type');
      case HandleType.left:
        return CrossAxisAlignment.end;
      case HandleType.right:
        return CrossAxisAlignment.start;
      case HandleType.collapsed:
        return CrossAxisAlignment.center;
    }
  }

  GlobalKey get key {
    switch (this) {
      case HandleType.none:
        throw UnsupportedError('Unsupported handle type');
      case HandleType.left:
        return _leftHandleKey;
      case HandleType.right:
        return _rightHandleKey;
      case HandleType.collapsed:
        return _collapsedHandleKey;
    }
  }
}

abstract class _IDragHandle extends StatelessWidget {
  const _IDragHandle({
    super.key,
    required this.handleHeight,
    this.handleColor = Colors.black,
    this.handleWidth = 2.0,
    this.handleBallWidth = 6.0,
    this.debugPaintSizeEnabled = false,
    this.onDragging,
    required this.handleType,
  });

  final Color handleColor;
  final double handleWidth;
  final double handleHeight;
  final double handleBallWidth;
  final HandleType handleType;
  final bool debugPaintSizeEnabled;
  final ValueChanged<bool>? onDragging;
}

class DragHandle extends _IDragHandle {
  const DragHandle({
    super.key,
    required super.handleHeight,
    super.handleColor,
    super.handleWidth,
    super.handleBallWidth,
    required super.handleType,
    super.debugPaintSizeEnabled,
    super.onDragging,
    this.touchAnchor = Offset.zero,
  });

  /// Patch: where the selection edge sits inside an iOS selection
  /// handle's touch target (see [_IOSSelectionHandle]).
  final Offset touchAnchor;

  @override
  Widget build(BuildContext context) {
    Widget child;

    if (PlatformExtension.isIOSTarget &&
        (handleType == HandleType.left || handleType == HandleType.right)) {
      return _IOSSelectionHandle(
        handleHeight: handleHeight,
        handleColor: handleColor,
        handleWidth: handleWidth,
        handleBallWidth: handleBallWidth,
        handleType: handleType,
        debugPaintSizeEnabled: debugPaintSizeEnabled,
        onDragging: onDragging,
        touchAnchor: touchAnchor,
      );
    } else if (PlatformExtension.isIOSTarget) {
      child = _IOSDragHandle(
        handleHeight: handleHeight,
        handleColor: handleColor,
        handleWidth: handleWidth,
        handleBallWidth: handleBallWidth,
        handleType: handleType,
        debugPaintSizeEnabled: debugPaintSizeEnabled,
        onDragging: onDragging,
      );
    } else if (PlatformExtension.isAndroidTarget) {
      child = _AndroidDragHandle(
        handleHeight: handleHeight,
        handleColor: handleColor,
        handleWidth: handleWidth,
        handleBallWidth: handleBallWidth,
        handleType: handleType,
        debugPaintSizeEnabled: debugPaintSizeEnabled,
        onDragging: onDragging,
      );
    } else {
      throw UnsupportedError('Unsupported platform');
    }

    if (debugPaintSizeEnabled) {
      child = ColoredBox(
        color: Colors.red.withValues(alpha: 0.5),
        child: child,
      );
    }

    if (handleType != HandleType.none && handleType != HandleType.collapsed) {
      child = Stack(
        clipBehavior: Clip.none,
        children: [
          if (handleType == HandleType.left)
            Positioned(
              left: 0,
              child: child,
            ),
          if (handleType == HandleType.right)
            Positioned(
              right: 0,
              child: child,
            ),
        ],
      );
    }

    return child;
  }
}

class _IOSDragHandle extends _IDragHandle {
  const _IOSDragHandle({
    required super.handleHeight,
    super.handleColor,
    super.handleWidth,
    super.handleBallWidth,
    required super.handleType,
    super.debugPaintSizeEnabled,
    super.onDragging,
  });

  @override
  Widget build(BuildContext context) {
    Widget child = Container(
      key: handleType.key,
      width: handleWidth,
      color: handleColor,
      height: handleHeight,
    );

    final editorState = context.read<EditorState>();
    child = GestureDetector(
      behavior: HitTestBehavior.opaque,
      dragStartBehavior: DragStartBehavior.down,
      onPanStart: (details) {
        editorState.service.selectionService.onPanStart(
          details,
          handleType.dragMode,
        );
        onDragging?.call(true);
      },
      onPanUpdate: (details) {
        editorState.service.selectionService.onPanUpdate(
          details,
          handleType.dragMode,
        );
        onDragging?.call(true);
      },
      onPanEnd: (details) {
        editorState.service.selectionService.onPanEnd(
          details,
          handleType.dragMode,
        );
        onDragging?.call(false);
      },
      child: child,
    );

    return child;
  }
}

/// Patch: the left and right selection handles on iOS.
///
/// Upstream's handle only hit-tested its 8pt ball column, partly outside its
/// parent's bounds, and used a plain pan that lost to the editor's long press
/// (which collapses the selection) and to any scrollable around the editor.
/// This one fills a touch target of at least 44x44 that [MobileSelectionHandle]
/// lays out around the visible handle, claims the pointer on press, and moves
/// the selection edge by how far the finger travels, so grabbing it off centre
/// does not make the edge jump.
class _IOSSelectionHandle extends StatefulWidget {
  const _IOSSelectionHandle({
    required this.handleHeight,
    required this.handleColor,
    required this.handleWidth,
    required this.handleBallWidth,
    required this.handleType,
    required this.debugPaintSizeEnabled,
    required this.onDragging,
    required this.touchAnchor,
  });

  final double handleHeight;
  final Color handleColor;
  final double handleWidth;
  final double handleBallWidth;
  final HandleType handleType;
  final bool debugPaintSizeEnabled;
  final ValueChanged<bool>? onDragging;
  final Offset touchAnchor;

  @override
  State<_IOSSelectionHandle> createState() => _IOSSelectionHandleState();
}

class _IOSSelectionHandleState extends State<_IOSSelectionHandle> {
  Offset _fingerToEdge = Offset.zero;
  Selection? _selection;

  AppFlowySelectionService get _service =>
      context.read<EditorState>().service.selectionService;

  void _onStart(DragStartDetails details) {
    final box = context.findRenderObject() as RenderBox;
    final edge = box.localToGlobal(widget.touchAnchor);
    _fingerToEdge = edge - details.globalPosition;
    _selection = _service.onPanStart(
      DragStartDetails(
        sourceTimeStamp: details.sourceTimeStamp,
        globalPosition: edge,
        localPosition: details.localPosition + _fingerToEdge,
      ),
      widget.handleType.dragMode,
    );
    widget.onDragging?.call(true);
  }

  void _onUpdate(DragUpdateDetails details) {
    final selection = _service.onPanUpdate(
      DragUpdateDetails(
        sourceTimeStamp: details.sourceTimeStamp,
        delta: details.delta,
        primaryDelta: details.primaryDelta,
        globalPosition: details.globalPosition + _fingerToEdge,
        localPosition: details.localPosition + _fingerToEdge,
      ),
      widget.handleType.dragMode,
    );
    if (selection != null && selection.normalized != _selection?.normalized) {
      HapticFeedback.selectionClick();
      _selection = selection;
    }
    widget.onDragging?.call(true);
  }

  void _onEnd(DragEndDetails details) {
    _service.onPanEnd(details, widget.handleType.dragMode);
    widget.onDragging?.call(false);
  }

  void _onCancel() => _onEnd(DragEndDetails());

  @override
  Widget build(BuildContext context) {
    Widget child = Center(
      child: _iosSelectionHandleColumn(
        handleType: widget.handleType,
        handleColor: widget.handleColor,
        handleWidth: widget.handleWidth,
        handleHeight: widget.handleHeight,
        handleBallWidth: widget.handleBallWidth,
      ),
    );
    if (widget.debugPaintSizeEnabled) {
      child = ColoredBox(
        color: Colors.red.withValues(alpha: 0.5),
        child: child,
      );
    }
    return RawGestureDetector(
      behavior: HitTestBehavior.opaque,
      gestures: {
        _HandleGrabRecognizer:
            GestureRecognizerFactoryWithHandlers<_HandleGrabRecognizer>(
          () => _HandleGrabRecognizer(debugOwner: this),
          (recognizer) {
            recognizer
              ..dragStartBehavior = DragStartBehavior.down
              ..onStart = _onStart
              ..onUpdate = _onUpdate
              ..onEnd = _onEnd
              ..onCancel = _onCancel;
          },
        ),
      },
      child: child,
    );
  }
}

/// Patch: a pan that wins the gesture arena the moment the finger
/// lands, so the editor's long press and tap and any scrollable around the
/// editor never get the pointer while a handle has it.
class _HandleGrabRecognizer extends PanGestureRecognizer {
  _HandleGrabRecognizer({super.debugOwner});

  @override
  void addAllowedPointer(PointerDownEvent event) {
    super.addAllowedPointer(event);
    resolvePointer(event.pointer, GestureDisposition.accepted);
  }
}

/// The iOS selection handle as drawn: a bar the height of the line with a
/// ball above it (left) or below it (right).
Widget _iosSelectionHandleColumn({
  required HandleType handleType,
  required Color handleColor,
  required double handleWidth,
  required double handleHeight,
  required double handleBallWidth,
}) {
  final ball = Container(
    width: handleBallWidth,
    height: handleBallWidth,
    decoration: BoxDecoration(
      color: handleColor,
      shape: BoxShape.circle,
    ),
  );
  final gap = SizedBox(width: handleBallWidth, height: handleBallWidth);
  return Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      handleType == HandleType.left ? ball : gap,
      Container(
        width: handleWidth,
        color: handleColor,
        height: handleHeight - 2.0 * handleBallWidth,
      ),
      handleType == HandleType.right ? ball : gap,
    ],
  );
}

// ignore: must_be_immutable
class _AndroidDragHandle extends _IDragHandle {
  _AndroidDragHandle({
    required super.handleHeight,
    super.handleColor,
    super.handleWidth,
    super.handleBallWidth,
    required super.handleType,
    super.debugPaintSizeEnabled,
    super.onDragging,
  });

  Selection? selection;

  @override
  Widget build(BuildContext context) {
    final editorState = context.read<EditorState>();
    Widget child = SizedBox(
      width: handleWidth,
      height: handleHeight - 2.0 * handleBallWidth,
    );

    if (handleType == HandleType.none) {
      return child;
    }

    final ballWidth = handleBallWidth * 2.0;

    child = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: handleType.crossAxisAlignment,
      children: [
        child,
        if (handleType == HandleType.collapsed)
          Transform.rotate(
            angle: pi / 4.0,
            child: Container(
              width: ballWidth,
              height: ballWidth,
              decoration: BoxDecoration(
                color: handleColor,
                borderRadius: BorderRadius.only(
                  topRight: Radius.circular(handleBallWidth),
                  bottomLeft: Radius.circular(handleBallWidth),
                  bottomRight: Radius.circular(handleBallWidth),
                ),
              ),
            ),
          ),
        if (handleType == HandleType.left)
          Container(
            width: ballWidth,
            height: ballWidth,
            decoration: BoxDecoration(
              color: handleColor,
              borderRadius: BorderRadius.only(
                topLeft: Radius.circular(handleBallWidth),
                bottomLeft: Radius.circular(handleBallWidth),
                bottomRight: Radius.circular(handleBallWidth),
              ),
            ),
          ),
        if (handleType == HandleType.right)
          Container(
            width: ballWidth,
            height: ballWidth,
            decoration: BoxDecoration(
              color: handleColor,
              borderRadius: BorderRadius.only(
                topRight: Radius.circular(handleBallWidth),
                bottomLeft: Radius.circular(handleBallWidth),
                bottomRight: Radius.circular(handleBallWidth),
              ),
            ),
          ),
      ],
    );

    child = GestureDetector(
      behavior: HitTestBehavior.opaque,
      dragStartBehavior: DragStartBehavior.down,
      onPanStart: (details) {
        selection = editorState.service.selectionService.onPanStart(
          details.translate(0, -ballWidth),
          handleType.dragMode,
        );
        onDragging?.call(true);
      },
      onPanUpdate: (details) {
        final selection = editorState.service.selectionService.onPanUpdate(
          details.translate(0, -ballWidth),
          handleType.dragMode,
        );
        if (this.selection != selection) {
          HapticFeedback.selectionClick();
        }
        this.selection = selection;
        onDragging?.call(true);
      },
      onPanEnd: (details) {
        editorState.service.selectionService.onPanEnd(
          details,
          handleType.dragMode,
        );
        onDragging?.call(false);
      },
      child: child,
    );

    return child;
  }
}

extension on DragStartDetails {
  DragStartDetails translate(double dx, double dy) {
    return DragStartDetails(
      sourceTimeStamp: sourceTimeStamp,
      globalPosition: Offset(globalPosition.dx + dx, globalPosition.dy + dy),
      localPosition: Offset(localPosition.dx + dx, localPosition.dy + dy),
    );
  }
}

extension on DragUpdateDetails {
  DragUpdateDetails translate(double dx, double dy) {
    return DragUpdateDetails(
      sourceTimeStamp: sourceTimeStamp,
      globalPosition: Offset(globalPosition.dx + dx, globalPosition.dy + dy),
      localPosition: Offset(localPosition.dx + dx, localPosition.dy + dy),
      delta: Offset(delta.dx + dx, delta.dy + dy),
      primaryDelta: primaryDelta,
    );
  }
}
