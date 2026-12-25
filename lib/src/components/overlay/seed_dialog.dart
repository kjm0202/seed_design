import '../../localization/seed_localizations.dart';

import 'dart:math' as math;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../foundations/motion/seed_motion.dart';

import '../../foundations/feedback/seed_scale_feedback.dart';

import '../../foundations/dimensions/seed_dimension.dart';
import '../../foundations/radius/seed_radius.dart';
import '../../theme/seed_theme.dart';
import '../button/seed_button.dart';
import 'seed_anchored_overlay.dart';
import 'seed_dialog_barrier_animation.dart';
import 'seed_dialog_safe_area.dart';
import 'seed_overlay_escape_layer.dart';
import '../layout/seed_scroll_area.dart';

void _closeSeedDialog(
  BuildContext context,
  SeedOverlayDismissReason reason, [
  Object? result,
]) {
  final scope = SeedOverlayScope.maybeOf(context);
  if (scope != null) {
    scope.close(reason);
  } else if (ModalRoute.of(context) case final _SeedDialogRoute route) {
    route.dismiss(reason, result);
  } else {
    Navigator.of(context).pop(result);
  }
}

/// Pushes a modal SEED dialog route and completes with its Navigator result.
///
/// Supply exactly one of [child] or [builder]. [useRootNavigator] defaults to
/// true; [routeSettings], [requestFocus], [anchorPoint],
/// [traversalEdgeBehavior], and [useSafeArea] configure the Flutter route.
/// Tab and Shift+Tab stay in the dialog unless [traversalEdgeBehavior]
/// explicitly selects another policy.
/// [barrierDismissible] and [closeOnEscape] independently control outside-tap
/// and Escape dismissal, both enabled by default. [barrierLabel] provides an
/// accessible scrim label; [barrierColor] defaults to the theme overlay color.
/// Outside dismissal honors the route's pop guards, including `PopScope`.
/// [onDismissed] receives the recorded [SeedOverlayDismissReason] when the
/// Navigator result is settled, before this function's future completes.
/// The route can still be mounted while the exit animation runs.
Future<T?> showSeedDialog<T>({
  required BuildContext context,
  Widget? child,
  WidgetBuilder? builder,
  bool useRootNavigator = true,
  RouteSettings? routeSettings,
  bool useSafeArea = true,
  bool? requestFocus,
  Offset? anchorPoint,
  TraversalEdgeBehavior? traversalEdgeBehavior,
  String? barrierLabel,
  Color? barrierColor,
  bool barrierDismissible = true,
  bool closeOnEscape = true,
  ValueChanged<SeedOverlayDismissReason>? onDismissed,
}) {
  assert(
    (child == null) != (builder == null),
    'Provide exactly one of child or builder.',
  );
  final navigator = Navigator.of(context, rootNavigator: useRootNavigator);
  final route = _SeedDialogRoute<T>(
    context: context,
    contentBuilder: builder ?? (_) => child!,
    themes: InheritedTheme.capture(from: context, to: navigator.context),
    settings: routeSettings,
    useSafeArea: useSafeArea,
    requestFocus: requestFocus ?? navigator.widget.requestFocus,
    anchorPoint: anchorPoint,
    traversalEdgeBehavior:
        traversalEdgeBehavior ?? TraversalEdgeBehavior.closedLoop,
    barrierLabel: barrierLabel,
    barrierColor: barrierColor ?? context.seedColor.bg.overlay,
    dismissible: barrierDismissible,
    closeOnEscape: closeOnEscape,
  );
  return navigator
      .push<T>(route)
      .whenComplete(() => onDismissed?.call(route.reason));
}

class _SeedDialogRoute<T> extends DialogRoute<T> {
  final _children = <VoidCallback>{};

  _SeedDialogRoute({
    required super.context,
    required WidgetBuilder contentBuilder,
    required CapturedThemes themes,
    super.settings,
    required bool useSafeArea,
    super.requestFocus,
    super.anchorPoint,
    super.traversalEdgeBehavior,
    super.barrierLabel,
    required Color barrierColor,
    required bool dismissible,
    required bool closeOnEscape,
  }) : reduceMotion = MediaQuery.disableAnimationsOf(context),
       super(
         barrierDismissible: dismissible,
         barrierColor: barrierColor,
         themes: themes,
         useSafeArea: false,
         builder: (routeContext) {
           final dialog = CallbackShortcuts(
             bindings: {
               const SingleActivator(LogicalKeyboardKey.escape): () {
                 if (SeedOverlayEscapeLayer.handleInRoute(routeContext)) return;
                 if (closeOnEscape) {
                   (ModalRoute.of(routeContext)! as _SeedDialogRoute<T>)
                       .dismiss(SeedOverlayDismissReason.escapeKey);
                 }
               },
             },
             child: Focus(
               // Holds initial focus without being a Tab stop of its own.
               skipTraversal: true,
               autofocus: requestFocus ?? true,
               child: SeedModalParent(
                 children: (ModalRoute.of(routeContext)! as _SeedDialogRoute<T>)
                     ._children,
                 child: Builder(builder: contentBuilder),
               ),
             ),
           );
           return useSafeArea ? SeedDialogSafeArea(child: dialog) : dialog;
         },
       );
  final bool reduceMotion;
  SeedOverlayDismissReason reason = SeedOverlayDismissReason.programmatic;
  bool _poppingFromBarrier = false;
  late final _barrierAnimation = createSeedDialogBarrierAnimation(animation!);

  @override
  void didComplete(T? result) {
    super.didComplete(result);
    // Navigator is locked during didComplete.
    Future.microtask(() {
      for (final close in _children.toList()) {
        close();
      }
    });
  }

  @override
  void dispose() {
    _barrierAnimation.dispose();
    super.dispose();
  }

  void dismiss(SeedOverlayDismissReason reason, [Object? result]) {
    if (!isActive || animation?.status == AnimationStatus.reverse) return;
    this.reason = reason;
    if (isCurrent) {
      navigator?.pop(result);
    } else {
      navigator?.removeRoute<T>(this, result as T?);
    }
  }

  Future<void> _dismissFromBarrier() async {
    if (!isCurrent || SeedOverlayEscapeLayer.hasPanelAbove(this)) return;
    // Follow Navigator.maybePop for this route so the dismissal reason can be
    // set synchronously with the accepted pop, after any legacy async veto.
    // ignore: deprecated_member_use
    if (await willPop() == RoutePopDisposition.doNotPop || !isCurrent) return;
    if (SeedOverlayEscapeLayer.hasPanelAbove(this)) return;
    switch (popDisposition) {
      case RoutePopDisposition.bubble:
        return;
      case RoutePopDisposition.doNotPop:
        onPopInvokedWithResult(false, null);
      case RoutePopDisposition.pop:
        _poppingFromBarrier = true;
        try {
          navigator!.pop<T>();
        } finally {
          _poppingFromBarrier = false;
        }
    }
  }

  @override
  bool didPop(T? result) {
    final popped = super.didPop(result);
    if (popped && _poppingFromBarrier) {
      reason = SeedOverlayDismissReason.outside;
    }
    return popped;
  }

  @override
  Duration get transitionDuration =>
      reduceMotion ? Duration.zero : SeedDuration.d4;
  @override
  Duration get reverseTransitionDuration =>
      reduceMotion ? Duration.zero : SeedDuration.d2;
  @override
  Widget buildModalBarrier() => AnimatedModalBarrier(
    color: _barrierAnimation.drive(
      ColorTween(begin: Colors.transparent, end: barrierColor),
    ),
    dismissible: barrierDismissible,
    barrierSemanticsDismissible: barrierDismissible,
    semanticsLabel: barrierLabel,
    onDismiss: _dismissFromBarrier,
  );
  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => FadeTransition(
    opacity: animation.drive(
      CurveTween(
        curve: animation.status == AnimationStatus.reverse
            ? SeedCurves.exit.flipped
            : SeedCurves.enterExpressive,
      ),
    ),
    child: ScaleTransition(
      scale: animation.status == AnimationStatus.reverse
          ? const AlwaysStoppedAnimation(1.0)
          : animation
                .drive(CurveTween(curve: SeedCurves.enterExpressive))
                .drive(Tween(begin: 1.3, end: 1.0)),
      child: child,
    ),
  );
}

const _automaticCancelText = '\u0000seed.cancel';

/// Pushes a SEED alert dialog and completes with the user's action result.
///
/// [title] is required; [description] is optional. [confirmText] defaults to
/// `확인`, while omitted [cancelText] defaults to `취소`; passing null to
/// [cancelText] omits the cancel action. [isCritical] applies critical action
/// styling. The modal backdrop is not dismissible by default, while Escape
/// closes unless [closeOnEscape] is false. Route ownership is chosen by
/// [useRootNavigator] (true by default); [routeSettings] and [requestFocus]
/// are Flutter Navigator options.
Future<bool?> showSeedAlertDialog({
  required BuildContext context,
  required String title,
  String? description,
  String? confirmText,
  String? cancelText = _automaticCancelText,
  bool useRootNavigator = true,
  RouteSettings? routeSettings,
  bool? requestFocus,
  bool isCritical = false,
  bool barrierDismissible = false,
  bool closeOnEscape = true,
}) {
  return showSeedDialog<bool>(
    context: context,
    useRootNavigator: useRootNavigator,
    routeSettings: routeSettings,
    requestFocus: requestFocus,
    barrierDismissible: barrierDismissible,
    closeOnEscape: closeOnEscape,
    child: SeedAlertDialog(
      title: title,
      description: description,
      confirmText: confirmText,
      cancelText: cancelText,
      isCritical: isCritical,
    ),
  );
}

// Flutter Web maps a self-named dialog to aria-label, but a descendant
// naming the route to aria-describedby. Native routes keep their headings.
String? _webDialogText(String? text) =>
    kIsWeb && text != null && text.trim().isNotEmpty ? text : null;

// A compound header can still render the supplied title. Do not announce
// fallback copy that was replaced by an unrelated custom header.
bool _containsTitle(Widget widget, String title) => switch (widget) {
  Text() =>
    (widget.semanticsLabel ?? widget.data ?? widget.textSpan?.toPlainText()) ==
        title,
  Flex() => widget.children.any((child) => _containsTitle(child, title)),
  Wrap() => widget.children.any((child) => _containsTitle(child, title)),
  Padding(:final child?) ||
  Flexible(:final child) ||
  Align(:final child?) => _containsTitle(child, title),
  _ => false,
};

String? _webDialogName(Widget? header, String? title) =>
    _webDialogText(switch (header) {
      null => title,
      Text() => header.semanticsLabel ?? header.data,
      Widget() =>
        kIsWeb && title != null && _containsTitle(header, title) ? title : null,
    });

/// Composable confirmation/alert dialog content, with optional action slots.
///
/// Use [showSeedAlertDialog] or `SeedAlertDialogTrigger` for route lifecycle.
/// This widget renders content only; [onConfirm] and [onCancel] customize
/// the corresponding actions. Default labels are localized Korean fallbacks.
class SeedAlertDialog extends StatelessWidget {
  /// Visible alert heading.
  final String title;

  /// Optional supporting message under [title].
  final String? description;
  final String? _confirmText;
  final String? _cancelText;

  /// Confirm button label, `확인` when unspecified.
  String get confirmText => _confirmText ?? '확인';

  /// Cancel label, `취소` when omitted and null when explicitly suppressed.
  String? get cancelText =>
      _cancelText == _automaticCancelText ? '취소' : _cancelText;

  /// Whether the confirmation action uses critical emphasis instead of neutral.
  final bool isCritical;

  /// Optional confirmation callback, invoked when the user confirms.
  final VoidCallback? onConfirm;

  /// Optional cancellation callback, invoked when the user cancels.
  final VoidCallback? onCancel;

  /// Optional replacement header, content, and footer composition slots.
  final Widget? header, body, footer;

  /// Creates alert content, allowing explicit null [cancelText] to hide cancel.
  const SeedAlertDialog({
    super.key,
    required this.title,
    this.description,
    String? confirmText,
    String? cancelText = _automaticCancelText,
    this.isCritical = false,
    this.onConfirm,
    this.onCancel,
    this.header,
    this.body,
    this.footer,
    // Keep public named parameters and non-nullable getters compatible.
    // ignore: prefer_initializing_formals
  }) : _confirmText = confirmText,
       // Preserve the public named parameter.
       // ignore: prefer_initializing_formals
       _cancelText = cancelText;

  @override
  Widget build(BuildContext context) {
    final colors = context.seedColor;
    final typography = context.seedTypography;
    final confirmText =
        _confirmText ?? SeedLocalizations.label(context, SeedLabel.confirm);
    final cancelText = _cancelText == _automaticCancelText
        ? SeedLocalizations.label(context, SeedLabel.cancel)
        : _cancelText;

    final name = _webDialogName(header, title);
    return Semantics(
      role: SemanticsRole.alertDialog,
      namesRoute: name != null,
      label: name,
      hint: _webDialogText(description),
      scopesRoute: true,
      explicitChildNodes: true,
      child: Center(
        child: Padding(
          padding:
              MediaQuery.viewInsetsOf(context) +
              const EdgeInsets.symmetric(horizontal: 32),
          child: Container(
            width: 272,
            decoration: BoxDecoration(
              color: colors.bg.layerFloating,
              borderRadius: SeedBorderRadius.r5,
            ),
            child: Material(
              color: Colors.transparent,
              borderRadius: SeedBorderRadius.r5,
              clipBehavior: Clip.antiAlias,
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(SeedDimension.x5),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Semantics(
                      namesRoute: !kIsWeb,
                      headingLevel: 2,
                      child:
                          header ??
                          Text(
                            title,
                            style: typography.t7Bold.copyWith(
                              color: colors.fg.neutral,
                            ),
                            textAlign: TextAlign.start,
                          ),
                    ),
                    if (description != null) ...[
                      const SizedBox(height: SeedDimension.x1_5),
                      Text(
                        description!,
                        style: typography.t5Regular.copyWith(
                          color: colors.fg.neutral,
                        ),
                        textAlign: TextAlign.start,
                      ),
                    ],
                    if (body != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: body,
                      ),
                    const SizedBox(height: SeedDimension.x4),
                    if (footer != null)
                      footer!
                    else
                      _SeedAlertActions(
                        cancelText: cancelText,
                        confirmText: confirmText,
                        children: [
                          if (cancelText != null)
                            SeedButton(
                              label: cancelText,
                              variant: SeedButtonVariant.neutralWeak,
                              onPressed: () {
                                if (onCancel != null) {
                                  onCancel!();
                                } else {
                                  _closeSeedDialog(
                                    context,
                                    SeedOverlayDismissReason.action,
                                    false,
                                  );
                                }
                              },
                            ),
                          SeedButton(
                            label: confirmText,
                            variant: isCritical
                                ? SeedButtonVariant.criticalSolid
                                : SeedButtonVariant.neutralSolid,
                            onPressed: () {
                              if (onConfirm != null) {
                                onConfirm!();
                              } else {
                                _closeSeedDialog(
                                  context,
                                  SeedOverlayDismissReason.action,
                                  true,
                                );
                              }
                            },
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Dialog width presets: `medium` is 480px, `large` is 800px.
enum SeedDialogSize {
  /// Maximum width 480px.
  medium,

  /// Maximum width 800px.
  large,
}

/// Equal-width actions, folding the primary action above the secondary action.
class _SeedAlertActions extends StatelessWidget {
  const _SeedAlertActions({
    required this.cancelText,
    required this.confirmText,
    required this.children,
  });
  final String? cancelText;
  final String confirmText;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      if (children.length == 1) return children.single;
      final painter = TextPainter(
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
        locale: Localizations.maybeLocaleOf(context),
        maxLines: 1,
      );
      final available =
          (constraints.maxWidth - 8) / 2 -
          SeedButtonSize.medium.padding.horizontal;
      final style = DefaultTextStyle.of(context).style
          .merge(context.seedTypography.t4Bold);
      bool fits(String text) {
        painter.text = TextSpan(text: text, style: style);
        painter.layout();
        return painter.width <= available;
      }

      final horizontal = fits(cancelText!) && fits(confirmText);
      painter.dispose();
      if (horizontal) {
        return Row(
          children: [
            Expanded(child: children.first),
            const SizedBox(width: 8),
            Expanded(child: children.last),
          ],
        );
      }
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [children.last, const SizedBox(height: 8), children.first],
      );
    },
  );
}

/// Composable SEED dialog surface with header, body, and footer.
///
/// [size] chooses a default maximum width of 480px (`medium`) or 800px
/// (`large`); explicit [maxWidth] overrides it. The body scrolls by default,
/// while footer actions stay fixed when there is room. In a short viewport,
/// the entire card scrolls if the header and footer leave too little body space.
/// Route behavior,
/// focus trapping, backdrop dismissal, and Escape are provided by
/// [showSeedDialog] or `SeedDialogTrigger`, not by this surface itself.
class SeedDialog extends StatelessWidget {
  /// Optional custom header that replaces automatic heading composition.
  final Widget? header;

  /// Optional heading text if [header] is absent.
  final String? title;

  /// Optional explanatory text. Can be supplied without a [title].
  final String? description;

  /// Required main dialog content.
  final Widget content;

  /// Optional custom footer, overriding auto-composed actions.
  final Widget? footer;

  /// Optional leading footer action in the auto-composed footer.
  final Widget? subAction;

  /// Optional secondary footer action.
  final Widget? secondaryAction;

  /// Optional primary footer action.
  final Widget? primaryAction;

  /// Displays the title-area close button; true by default.
  final bool showCloseButton;

  /// Effective maximum width, based on [size] unless explicitly overridden.
  final double maxWidth;
  final bool _hasCustomMaxWidth;

  /// Default width preset used when [maxWidth] is omitted.
  final SeedDialogSize size;

  /// Optional card height cap; defaults to 80% of the viewport height.
  final double? maxHeight;

  /// Body scrolling and scroll-fog visibility policies (both true by default).
  final bool scrollBody, showScrollFog;
  final EdgeInsetsGeometry _bodyPadding;

  /// Content padding. The default is 24px horizontally for a scrolling body.
  /// A non-scrolling body uses padding when explicitly supplied.
  EdgeInsetsGeometry get bodyPadding =>
      identical(_bodyPadding, _defaultBodyPadding)
      ? _scrollingBodyPadding
      : _bodyPadding;

  /// Creates the dialog card without pushing a route.
  ///
  /// [content] is required; [footer] takes precedence over individual
  /// [subAction], [secondaryAction], and [primaryAction] slots.
  const SeedDialog({
    super.key,
    this.header,
    this.title,
    this.description,
    required this.content,
    this.footer,
    this.subAction,
    this.secondaryAction,
    this.primaryAction,
    this.showCloseButton = true,
    double? maxWidth,
    this.size = SeedDialogSize.medium,
    this.maxHeight,
    this.scrollBody = true,
    this.showScrollFog = true,
    EdgeInsetsGeometry bodyPadding = _defaultBodyPadding,
  }) : maxWidth = maxWidth ?? (size == SeedDialogSize.large ? 800 : 480),
       _hasCustomMaxWidth = maxWidth != null,
       // Retain the public named parameter while tracking omission privately.
       // ignore: prefer_initializing_formals
       _bodyPadding = bodyPadding;

  @override
  Widget build(BuildContext context) {
    final colors = context.seedColor;
    final typography = context.seedTypography;
    final mediaQuery = MediaQuery.of(context);
    final double maxHeight = this.maxHeight ?? mediaQuery.size.height * 0.8;
    final body = scrollBody
        ? SeedScrollArea(
            padding: bodyPadding,
            showFog: showScrollFog,
            fogOnlyWhenScrollable: true,
            focusableWhenScrollable: true,
            fogSize: 48,
            showScrolledDivider:
                header != null ||
                title != null ||
                description != null ||
                showCloseButton,
            child: content,
          )
        : identical(_bodyPadding, _defaultBodyPadding)
        ? content
        : Padding(padding: bodyPadding, child: content);

    Widget? effectiveFooter = footer;
    if (effectiveFooter == null &&
        (subAction != null ||
            secondaryAction != null ||
            primaryAction != null)) {
      effectiveFooter = Row(
        children: [
          ?subAction,
          const Spacer(),
          if (secondaryAction != null) ...[
            secondaryAction!,
            if (primaryAction != null) const SizedBox(width: SeedDimension.x2),
          ],
          ?primaryAction,
        ],
      );
    }

    final name = _webDialogName(header, title);
    return SeedDialogSafeArea(
      child: Padding(
        padding: mediaQuery.viewInsets,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final availableWidth = math.min(
              constraints.maxWidth,
              mediaQuery.size.width,
            );
            final width = mediaQuery.size.width < 768
                ? math.min(
                    availableWidth * .9,
                    _hasCustomMaxWidth ? maxWidth : double.infinity,
                  )
                : math.min(math.max(0.0, availableWidth - 40), maxWidth);
            final heightLimit = math.min(maxHeight, constraints.maxHeight);
            final heading =
                header != null || title != null || description != null
                ? Padding(
                    padding: EdgeInsets.fromLTRB(
                      24,
                      24,
                      showCloseButton ? 52 : 24,
                      16,
                    ),
                    child:
                        header ??
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (title != null)
                              Semantics(
                                namesRoute: !kIsWeb,
                                header: true,
                                child: Text(
                                  title!,
                                  style: typography.t8Bold.copyWith(
                                    color: colors.fg.neutral,
                                  ),
                                ),
                              ),
                            if (description != null) ...[
                              if (title != null)
                                const SizedBox(height: SeedDimension.x1_5),
                              Text(
                                description!,
                                style: typography.t5Regular.copyWith(
                                  color: colors.fg.neutralMuted,
                                ),
                              ),
                            ],
                          ],
                        ),
                  )
                : SizedBox(height: showCloseButton ? 65 : 0);
            final card = Stack(
              children: [
                _DialogSections(
                  heightLimit: heightLimit,
                  scrollBody: scrollBody,
                  header: heading,
                  body: body,
                  footer: effectiveFooter == null
                      ? null
                      : Padding(
                          padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
                          child: effectiveFooter,
                        ),
                ),
                if (showCloseButton)
                  Positioned(
                    // Icon starts at top 28/right 24, with a 52px tap target.
                    top: 13,
                    right: 9,
                    child: Tooltip(
                      message: SeedLocalizations.label(
                        context,
                        SeedLabel.close,
                      ),
                      child: SeedPressable(
                        semanticsLabel: SeedLocalizations.label(
                          context,
                          SeedLabel.close,
                        ),
                        onTap: () => _closeSeedDialog(
                          context,
                          SeedOverlayDismissReason.closeButton,
                        ),
                        builder: (context, pressed) => Container(
                          width: 52,
                          height: 52,
                          decoration: BoxDecoration(
                            color: pressed
                                ? colors.bg.transparentPressed
                                : colors.bg.transparent,
                            borderRadius: SeedBorderRadius.r3,
                          ),
                          child: Icon(
                            Icons.close_rounded,
                            size: 22,
                            color: colors.fg.neutralSubtle,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            );
            return Center(
              child: Semantics(
                scopesRoute: true,
                explicitChildNodes: true,
                role: SemanticsRole.dialog,
                namesRoute: name != null,
                label: name,
                hint: header == null ? _webDialogText(description) : null,
                child: Container(
                  width: width,
                  constraints: BoxConstraints(
                    minHeight: math.min(
                      showCloseButton ? 65.0 : 0.0,
                      heightLimit,
                    ),
                    maxHeight: heightLimit,
                  ),
                  decoration: BoxDecoration(
                    color: colors.bg.layerFloating,
                    borderRadius: SeedBorderRadius.r5,
                  ),
                  child: Material(
                    color: Colors.transparent,
                    child: CustomScrollView(
                      primary: false,
                      shrinkWrap: true,
                      slivers: [SliverToBoxAdapter(child: card)],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

// Lay out the fixed sections once at their natural heights so this also works
// with custom headers and footers that need real constraints (e.g. LayoutBuilder).
class _DialogSections extends MultiChildRenderObjectWidget {
  _DialogSections({
    required this.heightLimit,
    required this.scrollBody,
    required Widget header,
    required Widget body,
    required Widget? footer,
  }) : super(children: [header, body, ?footer]);

  final double heightLimit;
  final bool scrollBody;

  @override
  _RenderDialogSections createRenderObject(BuildContext context) =>
      _RenderDialogSections(heightLimit, scrollBody);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderDialogSections renderObject,
  ) {
    renderObject.update(heightLimit, scrollBody);
  }
}

class _DialogSectionParentData extends ContainerBoxParentData<RenderBox> {}

class _RenderDialogSections extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _DialogSectionParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _DialogSectionParentData> {
  _RenderDialogSections(this._heightLimit, this._scrollBody);

  double _heightLimit;
  bool _scrollBody;

  void update(double heightLimit, bool scrollBody) {
    if (_heightLimit == heightLimit && _scrollBody == scrollBody) {
      return;
    }
    _heightLimit = heightLimit;
    _scrollBody = scrollBody;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _DialogSectionParentData) {
      child.parentData = _DialogSectionParentData();
    }
  }

  @override
  void performLayout() {
    final header = firstChild!;
    final body = childAfter(header)!;
    final footer = childAfter(body);
    final width = constraints.maxWidth;
    final fixedConstraints = BoxConstraints.tightFor(width: width);
    header.layout(fixedConstraints, parentUsesSize: true);
    footer?.layout(fixedConstraints, parentUsesSize: true);
    final available =
        _heightLimit - header.size.height - (footer?.size.height ?? 0);
    // Leave a full touch target in the body viewport or let the card scroll.
    // A custom non-scrolling body still receives a finite height constraint.
    final bodyHeightLimit = available >= SeedDimension.x12
        ? available
        : _scrollBody
        ? double.infinity
        : _heightLimit;
    body.layout(
      fixedConstraints.copyWith(maxHeight: bodyHeightLimit),
      parentUsesSize: true,
    );

    var y = 0.0;
    for (
      var section = firstChild;
      section != null;
      section = childAfter(section)
    ) {
      (section.parentData! as _DialogSectionParentData).offset = Offset(0, y);
      y += section.size.height;
    }
    size = constraints.constrain(Size(width, y));
  }

  @override
  void paint(PaintingContext context, Offset offset) =>
      defaultPaint(context, offset);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
}

// Distinguish an omitted inset from an explicit 24px inset in a const call.
const _scrollingBodyPadding = EdgeInsets.symmetric(horizontal: 24);
const _defaultBodyPadding = _DefaultDialogBodyPadding();

class _DefaultDialogBodyPadding extends EdgeInsets {
  const _DefaultDialogBodyPadding() : super.symmetric(horizontal: 24);
}

/// Keeps the responsive Dialog's configuration while preserving its body state.
SeedDialog seedDialogWithBody(
  SeedDialog dialog,
  Widget content, {
  bool asSheet = false,
}) {
  final padding = dialog.bodyPadding;
  final usesDefaultPadding =
      identical(dialog._bodyPadding, _defaultBodyPadding) &&
      identical(padding, _scrollingBodyPadding);
  return SeedDialog(
    key: dialog.key,
    title: dialog.title,
    description: dialog.description,
    header: dialog.header,
    content: content,
    footer: dialog.footer,
    subAction: dialog.subAction,
    secondaryAction: dialog.secondaryAction,
    primaryAction: dialog.primaryAction,
    showCloseButton: dialog.showCloseButton,
    maxWidth: dialog._hasCustomMaxWidth ? dialog.maxWidth : null,
    size: dialog.size,
    maxHeight: dialog.maxHeight,
    scrollBody: dialog.scrollBody,
    showScrollFog: dialog.showScrollFog,
    bodyPadding: usesDefaultPadding
        ? (asSheet
              ? const EdgeInsets.symmetric(horizontal: 16)
              : _defaultBodyPadding)
        : padding,
  );
}
