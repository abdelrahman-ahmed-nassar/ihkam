import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../memorization/models/memorization_observation.dart';

/// Displays RTL text-selection handles (top-right start handle, bottom-left end
/// handle) and an iOS-style floating callout menu for one-tap observation
/// recording.
class MushafSelectionOverlay extends StatelessWidget {
  final Rect startRect;
  final Rect endRect;
  final Rect unionBounds;
  final double pageWidth;
  final double viewportHeight;
  final ScrollController scrollController;
  final bool isDraggingHandle;
  final MemorizationObservation? overlappingObservation;
  final ValueChanged<bool> onHandleDragStart;
  final ValueChanged<Offset> onHandleDragUpdate;
  final VoidCallback onHandleDragEnd;
  final ValueChanged<ObservationType> onSelectType;
  final VoidCallback onRepeatExisting;
  final VoidCallback onOpenNoteSheet;

  const MushafSelectionOverlay({
    super.key,
    required this.startRect,
    required this.endRect,
    required this.unionBounds,
    required this.pageWidth,
    required this.viewportHeight,
    required this.scrollController,
    required this.isDraggingHandle,
    this.overlappingObservation,
    required this.onHandleDragStart,
    required this.onHandleDragUpdate,
    required this.onHandleDragEnd,
    required this.onSelectType,
    required this.onRepeatExisting,
    required this.onOpenNoteSheet,
  });

  static const double _handleHitWidth = 44.0;
  static const double _handleHitHeight = 42.0;
  static const double _knobDiameter = 12.0;

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    final accent = palette.accentGreen;

    final startStemX = startRect.right.clamp(1.0, pageWidth - 1.0);
    final endStemX = endRect.left.clamp(1.0, pageWidth - 1.0);

    final startHitLeft = (startStemX - _handleHitWidth / 2)
        .clamp(0.0, math.max(0.0, pageWidth - _handleHitWidth))
        .toDouble();
    final startHitTop = math.max(0.0, startRect.top - 24.0);

    final endHitLeft = (endStemX - _handleHitWidth / 2)
        .clamp(0.0, math.max(0.0, pageWidth - _handleHitWidth))
        .toDouble();
    final endHitTop = math.max(0.0, endRect.bottom - 18.0);

    return Stack(
      clipBehavior: Clip.none,
      children: [
        // Visual stems + knobs (IgnorePointer so only the dedicated 44x42
        // handle hit targets intercept touches).
        Positioned(
          left: startStemX - _knobDiameter / 2,
          top: startRect.top - _knobDiameter + 2,
          child: IgnorePointer(
            child: _SelectionHandleGraphic(
              color: accent,
              borderColor: palette.paperBg,
              lineHeight: startRect.height,
              knobDiameter: _knobDiameter,
              knobAtTop: true,
            ),
          ),
        ),
        Positioned(
          left: endStemX - _knobDiameter / 2,
          top: endRect.top,
          child: IgnorePointer(
            child: _SelectionHandleGraphic(
              color: accent,
              borderColor: palette.paperBg,
              lineHeight: endRect.height,
              knobDiameter: _knobDiameter,
              knobAtTop: false,
            ),
          ),
        ),

        // Interactive start handle (RTL leading edge, top-right).
        Positioned(
          left: startHitLeft,
          top: startHitTop,
          width: _handleHitWidth,
          height: _handleHitHeight,
          child: _HandleDragTarget(
            onDragStart: () => onHandleDragStart(true),
            onDragUpdate: onHandleDragUpdate,
            onDragEnd: onHandleDragEnd,
          ),
        ),

        // Interactive end handle (RTL trailing edge, bottom-left).
        Positioned(
          left: endHitLeft,
          top: endHitTop,
          width: _handleHitWidth,
          height: _handleHitHeight,
          child: _HandleDragTarget(
            onDragStart: () => onHandleDragStart(false),
            onDragUpdate: onHandleDragUpdate,
            onDragEnd: onHandleDragEnd,
          ),
        ),

        // Floating iOS-style callout menu (hidden while actively dragging).
        if (!isDraggingHandle)
          ListenableBuilder(
            listenable: scrollController,
            builder: (context, _) {
              final viewportTop =
                  scrollController.hasClients ? scrollController.offset : 0.0;
              return Positioned(
                left: 0,
                right: 0,
                top: viewportTop,
                height: viewportHeight,
                child: CustomSingleChildLayout(
                  delegate: _CalloutMenuLayoutDelegate(
                    selectionBounds: unionBounds,
                    viewportTop: viewportTop,
                  ),
                  child: _SelectionCalloutMenu(
                    maxWidth: math.max(160.0, pageWidth - 24.0),
                    overlappingObservation: overlappingObservation,
                    onSelectType: onSelectType,
                    onRepeatExisting: onRepeatExisting,
                    onOpenNoteSheet: onOpenNoteSheet,
                  ),
                ),
              );
            },
          ),
      ],
    );
  }
}

class _SelectionHandleGraphic extends StatelessWidget {
  final Color color;
  final Color borderColor;
  final double lineHeight;
  final double knobDiameter;
  final bool knobAtTop;

  const _SelectionHandleGraphic({
    required this.color,
    required this.borderColor,
    required this.lineHeight,
    required this.knobDiameter,
    required this.knobAtTop,
  });

  @override
  Widget build(BuildContext context) {
    final knob = Container(
      width: knobDiameter,
      height: knobDiameter,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        border: Border.all(color: borderColor, width: 1.5),
      ),
    );
    final stem = Container(
      width: 2.0,
      height: math.max(8.0, lineHeight),
      color: color,
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: knobAtTop
          ? [knob, Transform.translate(offset: const Offset(0, -2), child: stem)]
          : [stem, Transform.translate(offset: const Offset(0, -2), child: knob)],
    );
  }
}

class _HandleDragTarget extends StatelessWidget {
  final VoidCallback onDragStart;
  final ValueChanged<Offset> onHandleDragUpdate;
  final VoidCallback onDragEnd;

  const _HandleDragTarget({
    required this.onDragStart,
    required ValueChanged<Offset> onDragUpdate,
    required this.onDragEnd,
  }) : onHandleDragUpdate = onDragUpdate;

  @override
  Widget build(BuildContext context) {
    return RawGestureDetector(
      behavior: HitTestBehavior.opaque,
      gestures: {
        _ImmediatePanGestureRecognizer:
            GestureRecognizerFactoryWithHandlers<_ImmediatePanGestureRecognizer>(
          () => _ImmediatePanGestureRecognizer(),
          (instance) {
            instance.dragStartBehavior = DragStartBehavior.down;
            instance.onStart = (_) => onDragStart();
            instance.onUpdate =
                (details) => onHandleDragUpdate(details.globalPosition);
            instance.onEnd = (_) => onDragEnd();
            instance.onCancel = onDragEnd;
          },
        ),
      },
      child: const SizedBox.expand(),
    );
  }
}

/// Claims the Gesture Arena immediately when a pointer lands on a handle so
/// ancestor scrollables ([PageView] / [SingleChildScrollView]) cannot steal
/// the drag.
class _ImmediatePanGestureRecognizer extends PanGestureRecognizer {
  @override
  void addAllowedPointer(PointerDownEvent event) {
    super.addAllowedPointer(event);
    resolve(GestureDisposition.accepted);
  }
}

class _CalloutMenuLayoutDelegate extends SingleChildLayoutDelegate {
  final Rect selectionBounds;
  final double viewportTop;

  _CalloutMenuLayoutDelegate({
    required this.selectionBounds,
    required this.viewportTop,
  });

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) {
    return BoxConstraints(
      maxWidth: math.max(0.0, constraints.maxWidth - 24.0),
      maxHeight: math.max(0.0, constraints.maxHeight - 16.0),
    );
  }

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    final localTop = selectionBounds.top - viewportTop;
    final localBottom = selectionBounds.bottom - viewportTop;
    final anchorX = selectionBounds.center.dx;

    final x = (anchorX - childSize.width / 2)
        .clamp(12.0, math.max(12.0, size.width - childSize.width - 12.0))
        .toDouble();

    final aboveY = localTop - childSize.height - 20.0;
    final belowY = localBottom + 20.0;

    final double y;
    if (aboveY >= 8.0) {
      y = aboveY;
    } else if (belowY + childSize.height <= size.height - 8.0) {
      y = belowY;
    } else {
      y = aboveY
          .clamp(
            8.0,
            math.max(8.0, size.height - childSize.height - 8.0),
          )
          .toDouble();
    }
    return Offset(x, y);
  }

  @override
  bool shouldRelayout(covariant _CalloutMenuLayoutDelegate oldDelegate) =>
      oldDelegate.selectionBounds != selectionBounds ||
      oldDelegate.viewportTop != viewportTop;
}

class _SelectionCalloutMenu extends StatelessWidget {
  final double maxWidth;
  final MemorizationObservation? overlappingObservation;
  final ValueChanged<ObservationType> onSelectType;
  final VoidCallback onRepeatExisting;
  final VoidCallback onOpenNoteSheet;

  const _SelectionCalloutMenu({
    required this.maxWidth,
    this.overlappingObservation,
    required this.onSelectType,
    required this.onRepeatExisting,
    required this.onOpenNoteSheet,
  });

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    final overlap = overlappingObservation;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: Material(
          color: palette.cardBg,
          elevation: 6,
          shadowColor: Colors.black.withValues(alpha: 0.22),
          borderRadius: BorderRadius.circular(14),
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: palette.borderSubtle),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (overlap != null) ...[
                    _RepeatChip(
                      observation: overlap,
                      onTap: onRepeatExisting,
                    ),
                    _MenuDivider(color: palette.borderSubtle),
                  ],
                  for (var i = 0; i < ObservationType.values.length; i++) ...[
                    _TypeChip(
                      type: ObservationType.values[i],
                      onTap: () => onSelectType(ObservationType.values[i]),
                    ),
                    if (i < ObservationType.values.length - 1)
                      const SizedBox(width: 2),
                  ],
                  _MenuDivider(color: palette.borderSubtle),
                  Tooltip(
                    message: 'إضافة ملاحظة',
                    child: InkWell(
                      borderRadius: BorderRadius.circular(10),
                      onTap: onOpenNoteSheet,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 6,
                        ),
                        child: Icon(
                          Icons.edit_note_rounded,
                          size: 19,
                          color: palette.ink,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _TypeChip extends StatelessWidget {
  final ObservationType type;
  final VoidCallback onTap;

  const _TypeChip({required this.type, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                color: type.swatchColor,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 5),
            Text(
              type.labelAr,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: palette.ink,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RepeatChip extends StatelessWidget {
  final MemorizationObservation observation;
  final VoidCallback onTap;

  const _RepeatChip({required this.observation, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final color = observation.type.swatchColor;
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        decoration: BoxDecoration(
          color: observation.type.gradedMarkerColor(observation.repeatCount),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.repeat_rounded, size: 14, color: color),
            const SizedBox(width: 3),
            Text(
              '+١',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MenuDivider extends StatelessWidget {
  final Color color;

  const _MenuDivider({required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 1,
      height: 18,
      margin: const EdgeInsets.symmetric(horizontal: 3),
      color: color,
    );
  }
}
