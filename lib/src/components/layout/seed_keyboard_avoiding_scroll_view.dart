import 'dart:math' as math;

import 'package:flutter/foundation.dart' show precisionErrorTolerance;
import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import '../../foundations/motion/seed_motion.dart';
import '../input/seed_field.dart';
import '../input/seed_segmented_text_input.dart';
import '../input/seed_text_field.dart';
import '../input/seed_text_input.dart';

/// Motion used when revealing the active form input.
enum SeedKeyboardAvoidingScrollBehavior {
  /// Animate to the target unless reduced motion is enabled.
  smooth,

  /// Jump to the target without changing descendant animations.
  instant,
}

/// A bounded vertical form viewport with an optional keyboard-avoiding footer.
///
/// Give this widget a finite width and height, for example in a scaffold body,
/// an [Expanded] slot, or a [SizedBox]. Put the form widgets in [content] and
/// screen actions in [footer]. Place any system safe-area padding around this
/// widget. The content owns its vertical scroll view.
class SeedKeyboardAvoidingScrollView extends StatefulWidget {
  /// Creates a vertical form viewport and optional fixed footer.
  const SeedKeyboardAvoidingScrollView({
    super.key,
    required this.content,
    this.footer,
    this.keyboardGap = 24,
    this.scrollBehavior = SeedKeyboardAvoidingScrollBehavior.smooth,
  }) : assert(keyboardGap >= 0 && keyboardGap < double.infinity);

  /// Form content in the vertical scroll viewport.
  final Widget content;

  /// An optional fixed region below the viewport and above the keyboard.
  final Widget? footer;

  /// Minimum bottom clearance for an input that fits while the IME is open.
  final double keyboardGap;

  /// How to reveal the focused input. Defaults to smooth scrolling.
  final SeedKeyboardAvoidingScrollBehavior scrollBehavior;

  @override
  State<SeedKeyboardAvoidingScrollView> createState() =>
      _SeedKeyboardAvoidingScrollViewState();
}

class _SeedKeyboardAvoidingScrollViewState
    extends State<SeedKeyboardAvoidingScrollView>
    with WidgetsBindingObserver {
  final _rootKey = GlobalKey();
  final _contentKey = GlobalKey();
  final _controller = ScrollController();
  bool _checkScheduled = false;
  double _gap = 0;
  bool _userScrolling = false;
  double _overlap = 0;
  double _inheritedKeyboardTop = double.infinity;
  (FocusNode, Rect, double)? _lastReveal;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    FocusManager.instance.addListener(_scheduleCheck);
  }

  @override
  void dispose() {
    FocusManager.instance.removeListener(_scheduleCheck);
    WidgetsBinding.instance.removeObserver(this);
    _controller.dispose();
    super.dispose();
  }

  @override
  void didChangeMetrics() => _scheduleCheck();

  void _scheduleCheck() {
    if (_checkScheduled) return;
    _checkScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkScheduled = false;
      if (mounted) _checkGeometry();
    });
  }

  void _checkGeometry() {
    final root = _rootKey.currentContext?.findRenderObject() as RenderBox?;
    if (root == null || !root.hasSize) return;

    final view = View.of(context);
    // An ancestor may report the size of its already-resized region through
    // MediaQuery. Platform insets belong to the actual FlutterView instead.
    final keyboardTop = view.viewInsets.bottom > 0
        ? (view.physicalSize.height - view.viewInsets.bottom) /
              view.devicePixelRatio
        : _inheritedKeyboardTop;
    final position = _controller.hasClients ? _controller.position : null;
    final focus = FocusManager.instance.primaryFocus;
    final focusContext = focus?.context;
    final editor = focusContext?.findAncestorStateOfType<EditableTextState>();
    final activePosition =
        position != null &&
            editor != null &&
            editor.widget.focusNode == focus &&
            !editor.widget.readOnly &&
            Scrollable.maybeOf(editor.context, axis: Axis.vertical)?.position ==
                position
        ? position
        : null;

    // A footer follows the keyboard even when the editor is outside the form.
    // Count any clearance already supplied by a smaller parent towards the gap.
    final avoid =
        keyboardTop.isFinite &&
        (activePosition != null || widget.footer != null);
    final covered = avoid
        ? root.size.height - root.globalToLocal(Offset(0, keyboardTop)).dy
        : 0.0;
    final overlap = covered.clamp(0.0, root.size.height);
    final gap = avoid
        ? (widget.keyboardGap + math.min(covered, 0.0)).clamp(
            0.0,
            widget.keyboardGap,
          )
        : 0.0;
    if (_gap != gap || _overlap != overlap) {
      _lastReveal = null;
      setState(() {
        _gap = gap;
        _overlap = overlap;
      });
      return;
    }
    if (activePosition != null && focus != null && focusContext != null) {
      if (!_userScrolling) {
        _revealFocusedInput(activePosition, focus, focusContext);
      }
    } else {
      _lastReveal = null;
    }
    if (avoid) {
      // Observe existing frames for parent layout and auto-resizing inputs.
      _scheduleCheck();
    }
  }

  void _revealFocusedInput(
    ScrollPosition position,
    FocusNode focus,
    BuildContext focusContext,
  ) {
    final contentContext = _contentKey.currentContext;
    if (!position.hasContentDimensions ||
        contentContext == null ||
        position.viewportDimension <= 0) {
      _lastReveal = null;
      return;
    }

    RenderBox? target;
    RenderBox? control;
    Rect? targetRect;
    focusContext.visitAncestorElements((element) {
      if (element == contentContext) return false;
      final parent = element.widget;
      final isField = parent is SeedTextField || parent is SeedField;
      if (parent is EditableText ||
          parent is TextField ||
          parent is SeedTextInput ||
          parent is SeedSegmentedTextInput ||
          isField) {
        final box = element.findRenderObject();
        if (box is! RenderBox || !box.hasSize) return true;
        if (!isField) control = box;
        if (box.size.height <= position.viewportDimension) {
          target = box;
          targetRect = Offset.zero & box.size;
        } else if (isField && control != null) {
          // Exclude the label first. For a growing textarea taller than the
          // viewport, follow the field bottom including its error message.
          final top = control!.localToGlobal(Offset.zero, ancestor: box).dy;
          final height = box.size.height;
          if (top >= 0 && top <= height) {
            target = box;
            targetRect = Rect.fromLTRB(
              0,
              height - top <= position.viewportDimension ? top : height,
              box.size.width,
              height,
            );
          }
        }
      }
      return true;
    });
    final box = target;
    final rect = targetRect;
    if (box == null || rect == null) {
      _lastReveal = null;
      return;
    }

    // Content-local bounds stay stable as the user scrolls.
    final bounds = MatrixUtils.transformRect(
      box.getTransformTo(contentContext.findRenderObject()),
      rect,
    );
    final signature = (focus, bounds, position.viewportDimension);
    if (signature == _lastReveal) return;
    _lastReveal = signature;

    final viewport = RenderAbstractViewport.of(box);
    final top = viewport.getOffsetToReveal(box, 0, rect: rect).offset;
    final bottom = viewport.getOffsetToReveal(box, 1, rect: rect).offset;
    final offset = position.pixels
        .clamp(math.min(top, bottom), top)
        .clamp(position.minScrollExtent, position.maxScrollExtent)
        .toDouble();
    if ((offset - position.pixels).abs() < precisionErrorTolerance) return;
    if (widget.scrollBehavior == SeedKeyboardAvoidingScrollBehavior.instant ||
        (MediaQuery.maybeDisableAnimationsOf(context) ?? false)) {
      position.jumpTo(offset);
    } else {
      position.animateTo(
        offset,
        duration: SeedDuration.d4,
        curve: SeedCurves.easing,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final inset = MediaQuery.maybeViewInsetsOf(context)?.bottom ?? 0;
    final size = MediaQuery.maybeSizeOf(context);
    _inheritedKeyboardTop = inset > 0 && size != null
        ? size.height - inset
        : double.infinity;
    _scheduleCheck();

    return SizedBox.expand(
      key: _rootKey,
      child: Padding(
        padding: EdgeInsets.only(bottom: _overlap),
        child: LayoutBuilder(
          builder: (context, constraints) {
            _scheduleCheck();
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(bottom: _gap),
                    child: NotificationListener<ScrollNotification>(
                      onNotification: (notification) {
                        if (notification.depth != 0) return false;
                        if (notification is ScrollStartNotification &&
                            notification.dragDetails != null) {
                          _userScrolling = true;
                        } else if (notification is ScrollEndNotification &&
                            _userScrolling) {
                          _userScrolling = false;
                          _scheduleCheck();
                        }
                        return false;
                      },
                      child: SingleChildScrollView(
                        controller: _controller,
                        primary: false,
                        child: SizedBox(
                          key: _contentKey,
                          child: widget.content,
                        ),
                      ),
                    ),
                  ),
                ),
                if (widget.footer case final footer?)
                  ConstrainedBox(
                    constraints: BoxConstraints(
                      maxHeight: constraints.maxHeight,
                    ),
                    child: footer,
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}
