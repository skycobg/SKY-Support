import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

/// SKY: how far the mouse moves with the button down before a computer is dragged. Flutter's own
/// [Draggable] starts after one pixel and a slightly shaky double click would not connect any more.
const kSkyDragSlop = 8.0;

/// A computer in the address book that can be dragged with the mouse onto another one's place.
class SkyAbDrag extends StatelessWidget {
  final String id;
  final String label;

  /// Whether the dragged computer would come before this one, for the mark on its edge.
  final bool Function(String dragged) isBefore;
  final void Function(String dragged) onDropped;
  final Axis axis;
  final Widget child;

  const SkyAbDrag(
      {super.key,
      required this.id,
      required this.label,
      required this.isBefore,
      required this.onDropped,
      required this.axis,
      required this.child});

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.primary;
    return DragTarget<String>(
      onWillAcceptWithDetails: (d) => d.data != id,
      onAcceptWithDetails: (d) => onDropped(d.data),
      builder: (context, dragged, _) {
        Border? mark;
        if (dragged.isNotEmpty) {
          final side = BorderSide(color: color, width: 4);
          final before = isBefore(dragged.first!);
          mark = axis == Axis.horizontal
              ? Border(
                  left: before ? side : BorderSide.none,
                  right: before ? BorderSide.none : side)
              : Border(
                  top: before ? side : BorderSide.none,
                  bottom: before ? BorderSide.none : side);
        }
        return Container(
          foregroundDecoration: BoxDecoration(border: mark),
          child: _MouseDraggable(
            data: id,
            maxSimultaneousDrags: 1,
            dragAnchorStrategy: pointerDragAnchorStrategy,
            feedback: Material(
              elevation: 6,
              borderRadius: BorderRadius.circular(6),
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                child: Text(label),
              ),
            ),
            childWhenDragging: Opacity(opacity: 0.4, child: child),
            child: child,
          ),
        );
      },
    );
  }
}

class _MouseDraggable extends Draggable<String> {
  const _MouseDraggable(
      {required super.data,
      required super.maxSimultaneousDrags,
      required super.dragAnchorStrategy,
      required super.feedback,
      required super.childWhenDragging,
      required super.child});

  @override
  MultiDragGestureRecognizer createRecognizer(
          GestureMultiDragStartCallback onStart) =>
      _MouseDragRecognizer()..onStart = onStart;
}

class _MouseDragRecognizer extends MultiDragGestureRecognizer {
  // Only the mouse's left button: a finger scrolls the list and selects with a long press.
  _MouseDragRecognizer()
      : super(
            debugOwner: null,
            supportedDevices: const {PointerDeviceKind.mouse},
            allowedButtonsFilter: (buttons) => buttons == kPrimaryButton);

  @override
  MultiDragPointerState createNewPointerState(PointerDownEvent event) =>
      _MouseDragState(event.position, event.kind, gestureSettings);

  @override
  String get debugDescription => 'sky mouse drag';
}

class _MouseDragState extends MultiDragPointerState {
  _MouseDragState(super.initialPosition, super.kind, super.gestureSettings);

  @override
  void checkForResolutionAfterMove() {
    if (pendingDelta!.distance > kSkyDragSlop) {
      resolve(GestureDisposition.accepted);
    }
  }

  @override
  void accepted(GestureMultiDragStartCallback starter) =>
      starter(initialPosition);
}
