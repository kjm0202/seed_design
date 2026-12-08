import 'dart:math' as math;

import 'package:flutter/foundation.dart' show precisionErrorTolerance;
import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import '../../foundations/motion/seed_motion.dart';
import '../input/seed_field.dart';
import '../input/seed_segmented_text_input.dart';
import '../input/seed_text_field.dart';
import '../input/seed_text_input.dart';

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
  }) : assert(keyboardGap >= 0 && keyboardGap < double.infinity);

  /// Form content in the vertical scroll viewport.
  final Widget content;

  /// An optional fixed region below the viewport and above the keyboard.
  final Widget? footer;

  /// Minimum bottom clearance for an input that fits while the IME is open.
  final double keyboardGap;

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
  bool _keyboardVisible = false;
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
    final keyboardVisible = keyboardTop.isFinite;
    // Measure where the root actually ends. Scaffold and other ancestors can
    // already have moved that edge, even if the view still reports the IME.
    final overlap = keyboardVisible
        ? (root.size.height - root.globalToLocal(Offset(0, keyboardTop)).dy)
              .clamp(0.0, root.size.height)
        : 0.0;
    if (_keyboardVisible != keyboardVisible || _overlap != overlap) {
      _lastReveal = null;
      setState(() {
        _keyboardVisible = keyboardVisible;
        _overlap = overlap;
      });
      return;
    }
    _revealFocusedInput();
    if (keyboardVisible) {
      // Observe existing frames while open so parent layout, focus, and an
      // auto-resizing input can change without rebuilding this widget.
      _scheduleCheck();
    }
  }

  void _revealFocusedInput() {
    if (!_controller.hasClients) return;
    final position = _controller.position;
    final focus = FocusManager.instance.primaryFocus;
    final focusContext = focus?.context;
    final contentContext = _contentKey.currentContext;
    if (!position.hasContentDimensions ||
        focus == null ||
        focusContext == null ||
        contentContext == null ||
        position.viewportDimension <= 0 ||
        Scrollable.maybeOf(focusContext, axis: Axis.vertical)?.position !=
            position) {
      _lastReveal = null;
      return;
    }

    RenderBox? target;
    var editable = false;
    focusContext.visitAncestorElements((element) {
      if (element == contentContext) return false;
      final parent = element.widget;
      if (parent is EditableText && parent.focusNode == focus) {
        editable = !parent.readOnly;
      }
      if (editable &&
          (parent is EditableText ||
              parent is TextField ||
              parent is SeedTextInput ||
              parent is SeedTextField ||
              parent is SeedSegmentedTextInput ||
              parent is SeedField)) {
        final box = element.findRenderObject();
        if (box is RenderBox &&
            box.hasSize &&
            box.size.height <= position.viewportDimension) {
          target = box;
        }
      }
      return true;
    });
    final box = target;
    if (box == null) {
      _lastReveal = null;
      return;
    }

    // Content-local bounds stay stable as the user scrolls. Reveal only when
    // the focus, input layout, or usable viewport changes.
    final bounds = MatrixUtils.transformRect(
      box.getTransformTo(contentContext.findRenderObject()),
      Offset.zero & box.size,
    );
    final signature = (focus, bounds, position.viewportDimension);
    if (signature == _lastReveal) return;
    _lastReveal = signature;

    final viewport = RenderAbstractViewport.of(box);
    final top = viewport.getOffsetToReveal(box, 0).offset;
    final bottom = viewport.getOffsetToReveal(box, 1).offset;
    final offset = position.pixels
        .clamp(math.min(top, bottom), top)
        .clamp(position.minScrollExtent, position.maxScrollExtent)
        .toDouble();
    if ((offset - position.pixels).abs() < precisionErrorTolerance) return;
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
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
                    padding: EdgeInsets.only(
                      bottom: _keyboardVisible ? widget.keyboardGap : 0,
                    ),
                    child: SingleChildScrollView(
                      controller: _controller,
                      primary: false,
                      child: SizedBox(key: _contentKey, child: widget.content),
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
