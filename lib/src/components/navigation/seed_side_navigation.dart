import 'dart:math' as math;
import 'dart:ui' show SemanticsRole;

import 'package:material_ui/material_ui.dart';

import '../../foundations/colors/seed_color_scheme.dart';
import '../../foundations/colors/seed_palette.dart';
import '../../foundations/dimensions/seed_dimension.dart';
import '../../foundations/feedback/seed_scale_feedback.dart';
import '../../foundations/radius/seed_radius.dart';
import '../../foundations/typography/seed_typography.dart';
import '../../localization/seed_localizations.dart';
import '../../theme/seed_theme.dart';
import '../feedback/seed_help_bubble.dart';
import '../overlay/seed_anchored_overlay.dart';
import '../badge/seed_badge.dart';
import '../layout/scroll_focus_reveal.dart';
import '../layout/seed_divider.dart';
import '../overlay/seed_menu.dart' show SeedMenuSize;
import 'seed_navigation_menu.dart';

/// Surface tone for [SeedSideNavigation].
enum SeedSideNavTone {
  /// Standard neutral sidebar surface.
  neutral,

  /// Transparent sidebar surface that shows its parent background.
  transparent,
}

/// A 2nd-level sub item in [SeedSideNavigation].
class SeedSideNavSubItem {
  /// Creates a submenu destination identified by [id] and [label].
  ///
  /// [badge] supplies optional trailing status text, [onTap] runs when selected,
  /// and [enabled]/[disabled] jointly determine whether it accepts input.
  const SeedSideNavSubItem({
    required this.id,
    required this.label,
    this.badge,
    this.onTap,
    this.enabled = true,
    this.disabled = false,
  });

  /// Stable identity used by [SeedSideNavigation.selectedId] and for keyboard
  /// focus when reordered within the parent item.
  final String id;

  /// Visible and accessible destination text.
  final String label;

  /// Optional trailing status badge text.
  final String? badge;

  /// Optional activation callback for this destination.
  final VoidCallback? onTap;

  /// Dart compatibility flag, true by default. False disables the item.
  final bool enabled;

  /// Official SEED disabled flag, false by default. True disables the item
  /// even when [enabled] is true.
  final bool disabled;

  /// Effective enable state: [enabled] is true and [disabled] is false.
  bool get isEnabled => enabled && !disabled;
}

/// A 1st-level menu item in [SeedSideNavigation].
class SeedSideNavItem {
  /// Creates a top-level sidebar destination or collapsible submenu parent.
  ///
  /// [id] identifies selection, [label] names the destination, [icon] and
  /// [badge] add presentation, and [subItems] defines nested destinations.
  /// [onTap] handles direct activation; [enabled]/[disabled] gate interaction.
  /// [open] controls expanded state when non-null; [defaultOpen] initializes
  /// unmanaged expansion. [onOpenChange] receives the next expanded state;
  /// [onOpenChanged] is its deprecated compatibility alias.
  const SeedSideNavItem({
    required this.id,
    required this.label,
    this.icon,
    this.badge,
    this.subItems,
    this.onTap,
    this.enabled = true,
    this.disabled = false,
    this.open,
    this.defaultOpen = false,
    ValueChanged<bool>? onOpenChange,
    @Deprecated('Use onOpenChange instead.') ValueChanged<bool>? onOpenChanged,
  }) : onOpenChanged = onOpenChange ?? onOpenChanged,
       assert(onOpenChange == null || onOpenChanged == null);

  /// Stable identity used by [SeedSideNavigation.selectedId] and for keyboard
  /// focus when reordered within the group.
  final String id;

  /// Visible and accessible main-menu label.
  final String label;

  /// Optional leading icon, used also in collapsed icon-only navigation.
  final IconData? icon;

  /// Optional trailing badge text.
  final String? badge;

  /// Optional submenu destinations; their presence enables expansion.
  final List<SeedSideNavSubItem>? subItems;

  /// Callback when a selectable item is activated.
  final VoidCallback? onTap;

  /// Dart compatibility flag, true by default. False disables the item.
  final bool enabled;

  /// Official SEED disabled flag, false by default. True disables the item
  /// even when [enabled] is true.
  final bool disabled;

  /// Controlled expanded state when non-null; otherwise state is internal.
  final bool? open;

  /// Initial expansion for an unmanaged item; defaults to false.
  final bool defaultOpen;

  /// Deprecated alias of [onOpenChange].
  @Deprecated('Use onOpenChange instead.')
  final ValueChanged<bool>? onOpenChanged;

  /// React-style callback receiving the next expanded state.
  ///
  /// This getter aliases [onOpenChanged] for backwards compatibility.
  ValueChanged<bool>? get onOpenChange => onOpenChanged;

  /// Whether the item accepts input, combining [enabled] and [disabled].
  bool get isEnabled => enabled && !disabled;
}

/// A group of items in [SeedSideNavigation].
class SeedSideNavGroup {
  /// Groups the required [items] under an optional [label].
  const SeedSideNavGroup({this.label, required this.items});

  /// Optional section heading; a null value omits the heading.
  final String? label;

  /// First-level menu entries in display order.
  final List<SeedSideNavItem> items;
}

/// The official `useSideNavigationContext` value: the collapsed state of the
/// nearest side navigation and the means to change it.
///
/// Read it with [SeedSideNavigationProvider.of] or
/// [SeedSideNavigationProvider.maybeOf].
class SeedSideNavigationContextValue {
  const SeedSideNavigationContextValue._(
    this.collapsed,
    this._readCollapsed,
    this._setCollapsed, {
    required this.transitioning,
    this._owner,
  });

  /// Whether the side navigation is collapsed to its icon-only width.
  final bool collapsed;

  /// Whether the navigation is animating its width.
  ///
  /// Headers and footers see the local transition immediately. Outside a
  /// navigation, a provider reflects its participating roots after layout.
  /// A provider with no navigation, or a rejected request, stays idle.
  final bool transitioning;

  final _SeedSideNavigationProviderState? _owner;
  final bool Function() _readCollapsed;
  final ValueChanged<bool> _setCollapsed;

  /// Requests the given collapsed state. A parent-controlled navigation only
  /// reports the request through its `onCollapsedChange`.
  void setCollapsed(bool collapsed) => _setCollapsed(collapsed);

  /// Requests the opposite of the owner's current state. Uncontrolled
  /// changes are visible to the next toggle even before a rebuild.
  void toggle() => _setCollapsed(!_readCollapsed());
}

class _SeedSideNavigationScope extends InheritedWidget {
  const _SeedSideNavigationScope({required this.value, required super.child});

  final SeedSideNavigationContextValue value;

  @override
  bool updateShouldNotify(_SeedSideNavigationScope oldWidget) =>
      value.collapsed != oldWidget.value.collapsed ||
      value.transitioning != oldWidget.value.transitioning ||
      value._owner != oldWidget.value._owner;
}

/// The official `SideNavigation.Provider`: owns the collapsed state above a
/// [SeedSideNavigation] and its sibling content, so that a control outside
/// the navigation (for example a menu button in a [SeedSideNavigationInset])
/// can read and toggle it.
///
/// A [SeedSideNavigation] below a provider follows the provider's state
/// unless its own `collapsed` is set. Without a provider the navigation owns
/// its state as before, and still exposes it to its own `header` and
/// `footer` through [maybeOf].
class SeedSideNavigationProvider extends StatefulWidget {
  /// Creates a provider. [collapsed] is parent-controlled when non-null;
  /// otherwise [defaultCollapsed] (false) seeds internal state.
  /// [onCollapsedChange] receives each requested state.
  const SeedSideNavigationProvider({
    super.key,
    this.collapsed,
    this.defaultCollapsed = false,
    this.onCollapsedChange,
    required this.child,
  });

  /// Parent-controlled collapsed state, or null when managed here.
  final bool? collapsed;

  /// Initial collapsed state when [collapsed] is null.
  final bool defaultCollapsed;

  /// Receives the next collapsed state when a change is requested.
  final ValueChanged<bool>? onCollapsedChange;

  /// Subtree containing the navigation and the content beside it.
  final Widget child;

  /// The nearest side navigation state, or null outside a provider and a
  /// [SeedSideNavigation].
  static SeedSideNavigationContextValue? maybeOf(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<_SeedSideNavigationScope>()
          ?.value;

  /// The nearest side navigation state. Throws outside a provider and a
  /// [SeedSideNavigation], like the official strict hook.
  static SeedSideNavigationContextValue of(BuildContext context) {
    final value = maybeOf(context);
    assert(
      value != null,
      'SeedSideNavigationProvider.of() was called outside a '
      'SeedSideNavigationProvider or SeedSideNavigation.',
    );
    return value!;
  }

  @override
  State<SeedSideNavigationProvider> createState() =>
      _SeedSideNavigationProviderState();
}

class _SeedSideNavigationProviderState
    extends State<SeedSideNavigationProvider> {
  late bool _uncontrolled = widget.defaultCollapsed;

  bool get _collapsed => widget.collapsed ?? _uncontrolled;
  final _moving = <_SeedSideNavigationState>{};
  bool _transitioning = false;

  // Several roots may follow the same provider. Publish their aggregate
  // after the frame, once all moves, reversals and removals are known.
  void _track(_SeedSideNavigationState root, bool moving) {
    if (moving) {
      _moving.add(root);
    } else {
      _moving.remove(root);
    }
    if (_transitioning == _moving.isNotEmpty) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _transitioning != _moving.isNotEmpty) {
        setState(() => _transitioning = _moving.isNotEmpty);
      }
    });
  }

  void _setCollapsed(bool next) {
    if (next == _collapsed) return;
    if (widget.collapsed == null) setState(() => _uncontrolled = next);
    widget.onCollapsedChange?.call(next);
  }

  @override
  Widget build(BuildContext context) => _SeedSideNavigationScope(
    value: SeedSideNavigationContextValue._(
      _collapsed,
      () => _collapsed,
      _setCollapsed,
      transitioning: _transitioning,
      owner: this,
    ),
    child: widget.child,
  );
}

/// The official `SideNavigation.Inset`: the content area beside a
/// [SeedSideNavigation]. It takes the remaining width of the enclosing [Row]
/// and, like the official `overflow-y: auto`, scrolls vertically.
///
/// Set [scrollable] to false when [child] brings its own scroll view (a
/// `ListView`, a `CustomScrollView`, a `Scaffold`); it then receives the
/// bounded height directly. This is a Flutter extension.
class SeedSideNavigationInset extends StatelessWidget {
  /// Creates the content area; must be a child of a [Row] or horizontal
  /// [Flex].
  const SeedSideNavigationInset({
    super.key,
    required this.child,
    this.scrollable = true,
  });

  /// Page content shown beside the navigation.
  final Widget child;

  /// Whether to wrap [child] in a vertical scroll view; true by default.
  final bool scrollable;

  @override
  Widget build(BuildContext context) =>
      Expanded(child: scrollable ? SingleChildScrollView(child: child) : child);
}

/// A SEED Design Side Navigation drawer/sidebar component for desktop and tablet.
class SeedSideNavigation extends StatefulWidget {
  /// Builds a sidebar with [groups], optional [header], and [footer].
  ///
  /// [selectedId] highlights an item or subitem. [collapsed] controls
  /// expansion from the parent; [defaultCollapsed] initializes local state.
  /// Deprecated [isCollapsed] is an alias of [collapsed]. [onCollapsedChange]
  /// receives the next collapsed state, [onCollapsedChanged] is deprecated,
  /// and [onToggleCollapsed] is a no-argument compatibility callback.
  /// [showCollapseButton] displays a built-in control; [width] defaults to
  /// 240px, [collapsedWidth] to 56px. [collapseBelow] forces icon-only mode
  /// below a viewport width. [tone] defaults to neutral and [backgroundColor]
  /// optionally overrides the surface color. An optional `key` preserves
  /// Flutter widget identity.
  const SeedSideNavigation({
    super.key,
    this.header,
    this.footer,
    this.semanticsLabel,
    required this.groups,
    this.selectedId,
    bool? collapsed,
    @Deprecated('Use collapsed instead.') bool? isCollapsed,
    this.defaultCollapsed = false,
    this.onToggleCollapsed,
    ValueChanged<bool>? onCollapsedChange,
    @Deprecated('Use onCollapsedChange instead.')
    ValueChanged<bool>? onCollapsedChanged,
    this.showCollapseButton = false,
    this.width = 240.0,
    this.collapsedWidth = 56.0,
    this.tone = SeedSideNavTone.neutral,
    this.backgroundColor,
    this.collapseBelow,
    // ignore: prefer_initializing_formals
  }) : _isCollapsed = collapsed ?? isCollapsed,
       onCollapsedChanged = onCollapsedChange ?? onCollapsedChanged,
       assert(collapsed == null || isCollapsed == null),
       assert(onCollapsedChange == null || onCollapsedChanged == null);

  /// Header widget (brand logo, user profile, workspace switcher).
  final Widget? header;

  /// Footer widget (external links, settings, help).
  final Widget? footer;

  /// Accessible name of the navigation landmark (React `aria-label`).
  /// Use distinct names when more than one navigation is present.
  final String? semanticsLabel;

  /// Navigation item groups.
  final List<SeedSideNavGroup> groups;

  /// The currently active item or sub-item ID.
  ///
  /// An active sub-item reveals its parent, including when it loads later.
  /// A manually closed parent stays closed for the same selection.
  /// When provided, [SeedSideNavItem.open] controls its expansion.
  final String? selectedId;

  final bool? _isCollapsed;

  /// Initial collapsed state when [collapsed] is null (defaults to false).
  final bool defaultCollapsed;

  /// Controlled collapsed state, or null when internally managed.
  bool? get collapsed => _isCollapsed;

  /// Legacy effective collapsed flag, including [defaultCollapsed].
  /// Prefer [collapsed] for controlled input.
  @Deprecated('Use collapsed or defaultCollapsed instead.')
  bool get isCollapsed => _isCollapsed ?? defaultCollapsed;

  /// Callback when collapse toggle is clicked.
  final VoidCallback? onToggleCollapsed;

  /// Callback with the next collapsed state when toggled.
  @Deprecated('Use onCollapsedChange instead.')
  final ValueChanged<bool>? onCollapsedChanged;

  /// React-style callback reporting the next collapsed state.
  /// This getter aliases [onCollapsedChanged].
  ValueChanged<bool>? get onCollapsedChange => onCollapsedChanged;

  /// Whether to show the built-in collapse toggle button even without [onToggleCollapsed].
  final bool showCollapseButton;

  /// Width when expanded. Defaults to 240.
  final double width;

  /// Width when collapsed. Defaults to 56.
  final double collapsedWidth;

  /// Surface tone of the sidebar (`neutral` or `transparent`).
  final SeedSideNavTone tone;

  /// Optional explicit surface color, overriding [tone]'s default background.
  final Color? backgroundColor;

  /// Viewport-width threshold below which collapsed mode is forced.
  ///
  /// Null disables this responsive Flutter extension; measured width is from
  /// [MediaQuery] and does not modify the controlled [collapsed] property.
  final double? collapseBelow;

  @override
  /// Creates state for local expansion, collapse, and scroll tracking.
  State<SeedSideNavigation> createState() => _SeedSideNavigationState();
}

class _SeedSideNavigationState extends State<SeedSideNavigation>
    with SingleTickerProviderStateMixin {
  // A false entry records a manual close for the current selection.
  final Map<String, bool> _itemExpansion = {};
  final Set<String> _knownItemIds = {};
  final ScrollController _scrollController = ScrollController();
  late bool _uncontrolledCollapsed = widget.defaultCollapsed;
  bool _scrolled = false;
  bool? _previousCollapsed;
  _SeedSideNavigationProviderState? _tracking;
  late final _width = AnimationController(
    vsync: this,
    value: 1,
    duration: const Duration(milliseconds: 200),
  );
  final _extent = Tween<double>();
  bool get _transitioning => _width.isAnimating;
  double get _animatedWidth =>
      _extent.transform(Curves.easeInOut.transform(_width.value));

  // Open collapsed-sidebar flyout (SeedNavigationMenu value).
  String? _flyout;

  // An enclosing SeedSideNavigationProvider owns the state unless this
  // widget is controlled directly.
  SeedSideNavigationContextValue? get _provider =>
      SeedSideNavigationProvider.maybeOf(context);

  bool get _collapsed =>
      (widget._isCollapsed ??
          _provider?._readCollapsed() ??
          _uncontrolledCollapsed) ||
      (widget.collapseBelow != null &&
          MediaQuery.sizeOf(context).width < widget.collapseBelow!);

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_updateScrolled);
    _syncItemState();
  }

  @override
  void didUpdateWidget(SeedSideNavigation oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedId != widget.selectedId) {
      _itemExpansion.removeWhere((_, expanded) => !expanded);
    }
    _syncItemState(previous: oldWidget);
  }

  @override
  void dispose() {
    _tracking?._track(this, false);
    _width.dispose();
    _scrollController.removeListener(_updateScrolled);
    _scrollController.dispose();
    super.dispose();
  }

  void _updateScrolled() {
    final next = _scrollController.hasClients && _scrollController.offset > 0;
    if (_scrolled != next && mounted) {
      setState(() => _scrolled = next);
    }
  }

  void _syncItemState({SeedSideNavigation? previous}) {
    final currentIds = <String>{};
    final selectedId = widget.selectedId;
    String? availableFlyout;
    for (final group in widget.groups) {
      for (final item in group.items) {
        currentIds.add(item.id);
        if (_knownItemIds.add(item.id) && item.defaultOpen) {
          _itemExpansion[item.id] = true;
        }
        if (selectedId != null &&
            _itemExpansion[item.id] == null &&
            item.subItems?.any((sub) => sub.id == selectedId) == true) {
          _itemExpansion[item.id] = true;
        }
        if (item.id == _flyout && item.isEnabled && item.subItems != null) {
          // Clear a stale flyout if its last destination was removed. An
          // explicitly empty group still owns a label-only flyout.
          if (item.subItems!.isEmpty &&
              previous != null &&
              previous.groups.any(
                (group) => group.items.any(
                  (old) =>
                      old.id == item.id && old.subItems?.isNotEmpty == true,
                ),
              )) {
            continue;
          }
          availableFlyout = item.id;
        }
      }
    }
    _knownItemIds.retainAll(currentIds);
    _itemExpansion.removeWhere((id, _) => !currentIds.contains(id));
    _flyout = availableFlyout;
  }

  bool _isItemExpanded(SeedSideNavItem item) =>
      item.open ?? _itemExpansion[item.id] ?? false;

  void _toggleExpand(SeedSideNavItem item) {
    if (!item.isEnabled) return;
    final next = !_isItemExpanded(item);
    if (item.open == null) {
      setState(() => _itemExpansion[item.id] = next);
    }
    item.onOpenChanged?.call(next);
  }

  void _handleToggleCollapse() => _requestCollapsed(!_collapsed);

  void _requestCollapsed(bool next) {
    if (next == _collapsed) return;
    if (widget._isCollapsed == null) {
      final provider = _provider;
      if (provider != null) {
        provider.setCollapsed(next);
      } else {
        setState(() => _uncontrolledCollapsed = next);
      }
    }
    widget.onToggleCollapsed?.call();
    widget.onCollapsedChanged?.call(next);
  }

  // Only width changes gate flyouts. Retarget from the actual intermediate
  // width so reversing before the first tick also settles immediately.
  void _syncWidth(double target, bool reduceMotion) {
    if (reduceMotion || _extent.end == null) {
      _width.stop();
      _extent.begin = _extent.end = target;
    } else if (_extent.end != target) {
      final start = _animatedWidth;
      _extent.begin = start;
      _extent.end = target;
      if (start == target) {
        _width.stop();
      } else {
        _width.forward(from: 0).then((_) {
          if (mounted && !_transitioning) setState(() {});
        });
      }
    }
    final owner = _transitioning && widget._isCollapsed == null
        ? _provider?._owner
        : null;
    if (_tracking != owner) {
      _tracking?._track(this, false);
      _tracking = owner;
      _tracking?._track(this, true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.seedColor;
    final typography = context.seedTypography;
    final currentWidth = _collapsed ? widget.collapsedWidth : widget.width;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    // The registry installs collapsed overlays only after the root transition.
    if (!_collapsed && _previousCollapsed == true && !_transitioning) {
      // The registry remounts collapsibles after switching to flyouts.
      _knownItemIds.clear();
      _itemExpansion.clear();
      _syncItemState();
    }
    _syncWidth(currentWidth, reduceMotion);
    _previousCollapsed = _collapsed;
    // A flyout does not survive leaving collapsed mode.
    if (!_collapsed) _flyout = null;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final hasCollapseTrigger =
        widget.onToggleCollapsed != null ||
        widget.onCollapsedChanged != null ||
        widget.showCollapseButton;
    final effectiveBgColor =
        widget.backgroundColor ??
        (widget.tone == SeedSideNavTone.transparent
            ? Colors.transparent
            : (colors.isDark
                  ? SeedPalette.gray100Dark
                  : SeedPalette.gray100Light));

    // Header and footer widgets read the effective state, including a
    // collapse forced by [SeedSideNavigation.collapseBelow].
    return _SeedSideNavigationScope(
      value: SeedSideNavigationContextValue._(
        _collapsed,
        () => _collapsed,
        _requestCollapsed,
        transitioning: _transitioning,
      ),
      child: AnimatedBuilder(
        animation: _width,
        builder: (context, child) =>
            SizedBox(width: _animatedWidth, child: child),
        child: FocusTraversalGroup(
          child: _buildNavigation(
            context,
            colors: colors,
            typography: typography,
            currentWidth: currentWidth,
            reduceMotion: reduceMotion,
            rtl: rtl,
            hasCollapseTrigger: hasCollapseTrigger,
            effectiveBgColor: effectiveBgColor,
          ),
        ),
      ),
    );
  }

  static const _fadeHeight = 24.0;

  // Fade the content itself so a transparent sidebar still shows its parent.
  Widget _maskedContent(Widget child) => ShaderMask(
    blendMode: BlendMode.dstIn,
    shaderCallback: (bounds) =>
        const LinearGradient(
          begin: Alignment.bottomCenter,
          end: Alignment.topCenter,
          colors: [Colors.transparent, Colors.black],
        ).createShader(
          Rect.fromLTWH(
            0,
            bounds.height - _fadeHeight,
            bounds.width,
            _fadeHeight,
          ),
        ),
    child: NotificationListener<ScrollMetricsNotification>(
      onNotification: (notification) {
        if (notification.depth == 0) _updateScrolled();
        return false;
      },
      child: FocusTraversalGroup(child: child),
    ),
  );

  Widget _buildNavigation(
    BuildContext context, {
    required SeedColorScheme colors,
    required SeedTypography typography,
    required double currentWidth,
    required bool reduceMotion,
    required bool rtl,
    required bool hasCollapseTrigger,
    required Color effectiveBgColor,
  }) {
    Widget groupContent(SeedSideNavGroup group) {
      final keyedIds = <String>{};
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (group.label != null)
            _SeedSideNavPanel(
              expanded: !_collapsed,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: SeedDimension.x1_5,
                ),
                child: Text(
                  group.label!,
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.ellipsis,
                  style: typography.t4Bold.copyWith(
                    color: colors.fg.neutralMuted,
                  ),
                ),
              ),
            ),
          for (final item in group.items)
            KeyedSubtree(
              key: _itemKey(item.id, keyedIds),
              child: _buildMenuItem(context, item, colors),
            ),
        ],
      );
    }

    return Semantics(
      container: true,
      role: SemanticsRole.navigation,
      label: widget.semanticsLabel,
      child: AnimatedContainer(
        duration: reduceMotion
            ? Duration.zero
            : const Duration(milliseconds: 200),
        curve: Curves.easeInOut,
        decoration: BoxDecoration(
          color: effectiveBgColor,
          border:
              widget.tone == SeedSideNavTone.transparent &&
                  widget.backgroundColor == null
              ? null
              : Border(right: BorderSide(color: colors.stroke.neutralMuted)),
        ),
        child: ClipRect(
          child: OverflowBox(
            alignment: AlignmentDirectional.centerStart,
            minWidth: currentWidth - 1,
            maxWidth: currentWidth - 1,
            child: Column(
              children: [
                // Header & Collapse trigger
                if (widget.header != null || hasCollapseTrigger)
                  // The official trigger floats over a 64px header.
                  Stack(
                    children: [
                      SizedBox(
                        width: double.infinity,
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(minHeight: 64),
                          child: Padding(
                            padding: EdgeInsetsDirectional.only(
                              start: SeedDimension.x2,
                              top: SeedDimension.x2,
                              bottom: SeedDimension.x2,
                              end: hasCollapseTrigger
                                  ? SeedDimension.x13
                                  : SeedDimension.x2,
                            ),
                            child: Align(
                              alignment: AlignmentDirectional.centerStart,
                              child:
                                  (!_collapsed || !hasCollapseTrigger) &&
                                      widget.header != null
                                  ? widget.header!
                                  : const SizedBox.shrink(),
                            ),
                          ),
                        ),
                      ),
                      if (hasCollapseTrigger)
                        PositionedDirectional(
                          top: SeedDimension.x3,
                          end: _collapsed ? SeedDimension.x2 : SeedDimension.x3,
                          child: Tooltip(
                            message: SeedLocalizations.label(
                              context,
                              _collapsed
                                  ? SeedLabel.openSideNavigation
                                  : SeedLabel.closeSideNavigation,
                            ),
                            child: SeedPressable(
                              enableScale: false,
                              focusRingInside: true,
                              focusBorderRadius: SeedBorderRadius.r2,
                              semanticsLabel: SeedLocalizations.label(
                                context,
                                _collapsed
                                    ? SeedLabel.openSideNavigation
                                    : SeedLabel.closeSideNavigation,
                              ),
                              onTap: _handleToggleCollapse,
                              builder: (context, isEngaged) => Container(
                                width: SeedDimension.x10,
                                height: SeedDimension.x10,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: isEngaged
                                      ? colors.bg.transparentPressed
                                      : colors.bg.transparent,
                                  borderRadius: SeedBorderRadius.r2,
                                ),
                                child: Icon(
                                  _collapsed ? Icons.menu : Icons.menu_open,
                                  color: colors.fg.neutralSubtle,
                                  size: 18,
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),

                // Scrollable navigation content
                Expanded(
                  // Registry SideNavigationRoot: NavigationMenuProvider with
                  // placement right-start (toward the content, so left in
                  // RTL) and responsive size. Its delay group also covers
                  // the collapsed items' tooltips.
                  child: SeedNavigationMenu(
                    controlled: true,
                    value: _collapsed ? _flyout : null,
                    onValueChange: (value) {
                      if (mounted) setState(() => _flyout = value);
                    },
                    side: rtl ? SeedOverlaySide.left : SeedOverlaySide.right,
                    align: SeedOverlayAlign.start,
                    size: SeedMenuSize.responsive,
                    child: Stack(
                      children: [
                        _maskedContent(
                          SingleChildScrollView(
                            controller: _scrollController,
                            padding: const EdgeInsets.fromLTRB(
                              0,
                              8,
                              0,
                              _fadeHeight,
                            ),
                            child: ScrollFocusReveal(
                              bottom: _fadeHeight,
                              // Keep the first and last group reachable even
                              // when returning from a pinned action.
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  for (
                                    var i = 0;
                                    i < widget.groups.length;
                                    i++
                                  ) ...[
                                    if (i > 0 && !_collapsed)
                                      const SizedBox(height: SeedDimension.x2),
                                    groupContent(widget.groups[i]),
                                  ],
                                ],
                              ),
                            ),
                          ),
                        ),
                        if (_scrolled)
                          const Positioned(
                            top: 0,
                            left: 0,
                            right: 0,
                            child: SeedDivider(
                              key: ValueKey('seed-side-nav-scroll-divider'),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),

                // Footer
                if (widget.footer != null)
                  Padding(
                    padding: const EdgeInsets.all(SeedDimension.x2),
                    child: widget.footer!,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // Repeated IDs cannot identify distinct siblings. Keep duplicate entries
  // renderable without giving them conflicting keys.
  Key? _itemKey(String id, Set<String> keyedIds) =>
      keyedIds.add(id) ? ValueKey(id) : null;

  Widget _buildMenuItem(
    BuildContext context,
    SeedSideNavItem item,
    SeedColorScheme colors,
  ) {
    final isSelected = item.id == widget.selectedId;
    final hasSubItems = item.subItems != null;
    final isExpanded = _isItemExpanded(item);
    final isItemEnabled = item.isEnabled;
    final keyedSubIds = <String>{};
    final inactiveIconColor = colors.isDark
        ? SeedPalette.gray600Dark
        : SeedPalette.gray600Light;

    if (_collapsed) {
      // React marks a collapsed parent as current when a child is selected.
      final isCurrent =
          isSelected ||
          (item.subItems?.any((sub) => sub.id == widget.selectedId) ?? false);
      Widget surface(bool isEngaged) => _SeedSideNavItemSurface(
        selected: isCurrent,
        engaged: isEngaged,
        alignment: Alignment.center,
        child: Icon(
          item.icon ?? Icons.circle_outlined,
          size: 20,
          color: !isItemEnabled
              ? colors.fg.disabled
              : (isCurrent ? colors.fg.neutral : inactiveIconColor),
        ),
      );
      if (!_transitioning && hasSubItems && isItemEnabled) {
        // Official registry: a NavigationMenuRoot whose trigger is the item
        // button (tooltip disabled) and whose flyout groups the sub items
        // under the item label.
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: SeedDimension.x2),
          child: SeedNavigationMenuRoot(
            value: item.id,
            trigger: SeedNavigationMenuTrigger(
              selected: isCurrent,
              semanticsLabel: item.label,
              focusRingInside: true,
              focusBorderRadius: SeedBorderRadius.r2_5,
              builder: (context, open, isEngaged) => surface(isEngaged),
            ),
            content: SeedNavigationMenuContent(
              children: [
                SeedNavigationMenuGroup(
                  label: item.label,
                  children: [
                    for (final sub in item.subItems!)
                      SeedNavigationMenuItem(
                        key: _itemKey(sub.id, keyedSubIds),
                        label: sub.label,
                        current: sub.id == widget.selectedId,
                        // Only an explicit disable disables it; a missing
                        // onTap stays enabled as when expanded (12-04).
                        disabled: !sub.isEnabled,
                        onTap: sub.onTap,
                        suffixIcon: sub.badge == null
                            ? null
                            : SeedBadge(
                                label: sub.badge!,
                                tone: sub.id == widget.selectedId
                                    ? SeedBadgeTone.brand
                                    : SeedBadgeTone.neutral,
                              ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        );
      }
      final button = SeedPressable(
        enabled: isItemEnabled && !(_transitioning && hasSubItems),
        enableScale: false,
        selected: isCurrent,
        semanticsLabel: item.label,
        focusRingInside: true,
        focusBorderRadius: SeedBorderRadius.r2_5,
        onTap: item.onTap ?? () {},
        builder: (context, isEngaged) => surface(isEngaged),
      );
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: SeedDimension.x2),
        child: _transitioning
            ? button
            : SeedHelpBubbleTooltip(
                title: item.label,
                side: SeedOverlaySide.right,
                child: button,
              ),
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: SeedDimension.x2),
          child: SeedPressable(
            enabled: isItemEnabled,
            enableScale: false,
            selected: isSelected,
            expanded: hasSubItems ? isExpanded : null,
            focusRingInside: true,
            focusBorderRadius: SeedBorderRadius.r2_5,
            onTap: () {
              if (hasSubItems) {
                _toggleExpand(item);
              } else {
                item.onTap?.call();
              }
            },
            builder: (context, isEngaged) => _SeedSideNavItemSurface(
              selected: isSelected,
              engaged: isEngaged,
              padding: const EdgeInsets.symmetric(
                horizontal: SeedDimension.x2,
                vertical: SeedDimension.x3,
              ),
              child: _SideNavLabel(
                label: item.label,
                badge: item.badge,
                selected: isSelected,
                enabled: isItemEnabled,
                icon: item.icon,
                expanded: hasSubItems ? isExpanded : null,
              ),
            ),
          ),
        ),

        // Sub items
        if (hasSubItems)
          _SeedSideNavPanel(
            expanded: isExpanded,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: item.subItems!.map((sub) {
                final isSubSelected = sub.id == widget.selectedId;
                final isSubEnabled = isItemEnabled && sub.isEnabled;
                return Padding(
                  key: _itemKey(sub.id, keyedSubIds),
                  padding: const EdgeInsets.symmetric(
                    horizontal: SeedDimension.x2,
                  ),
                  child: SeedPressable(
                    enabled: isSubEnabled,
                    enableScale: false,
                    selected: isSubSelected,
                    focusRingInside: true,
                    focusBorderRadius: SeedBorderRadius.r2_5,
                    onTap: sub.onTap ?? () {},
                    builder: (context, isEngaged) => _SeedSideNavItemSurface(
                      selected: isSubSelected,
                      engaged: isEngaged,
                      padding: const EdgeInsetsDirectional.only(
                        start: SeedDimension.x10,
                        end: SeedDimension.x3,
                        top: SeedDimension.x1_5,
                        bottom: SeedDimension.x1_5,
                      ),
                      child: _SideNavLabel(
                        label: sub.label,
                        badge: sub.badge,
                        selected: isSubSelected,
                        enabled: isSubEnabled,
                        subItem: true,
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
      ],
    );
  }
}

class _SideNavLabel extends StatelessWidget {
  const _SideNavLabel({
    required this.label,
    required this.badge,
    required this.selected,
    required this.enabled,
    this.icon,
    this.expanded,
    this.subItem = false,
  });

  final String label;
  final String? badge;
  final bool selected;
  final bool enabled;
  final IconData? icon;
  final bool? expanded;
  final bool subItem;

  @override
  Widget build(BuildContext context) {
    final colors = context.seedColor;
    final text = context.seedTypography.t4Medium.copyWith(
      color: !enabled
          ? colors.fg.disabled
          : selected
          ? colors.fg.neutral
          : colors.fg.neutralMuted,
    );
    return LayoutBuilder(
      builder: (context, bounds) {
        // The recipe reserves a 20px icon and a 12px gap even without an
        // icon. A custom sidebar can be narrower than its fixed slots.
        final width = bounds.maxWidth;
        final prefix = subItem ? 0.0 : math.min(SeedDimension.x8, width);
        final arrow = expanded == null ? 0.0 : math.min(16.0, width - prefix);
        final remaining = width - prefix - arrow;
        final gap = subItem ? 0.0 : math.min(SeedDimension.x1, remaining);
        return Row(
          children: [
            if (!subItem)
              SizedBox(
                width: prefix,
                child: icon == null
                    ? null
                    : Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: Icon(
                          icon,
                          size: math.min(prefix, 20.0),
                          color: !enabled
                              ? colors.fg.disabled
                              : selected
                              ? colors.fg.neutral
                              : colors.isDark
                              ? SeedPalette.gray600Dark
                              : SeedPalette.gray600Light,
                        ),
                      ),
              ),
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.ellipsis,
                style: text,
              ),
            ),
            if (badge != null) ...[
              SeedBadge(
                label: badge!,
                maxWidth: remaining - gap,
                tone: selected ? SeedBadgeTone.brand : SeedBadgeTone.neutral,
              ),
              if (gap > 0) SizedBox(width: gap),
            ],
            if (expanded != null)
              AnimatedRotation(
                turns: expanded! ? 0.5 : 0,
                duration: const Duration(milliseconds: 200),
                curve: Curves.easeInOut,
                child: Icon(
                  Icons.keyboard_arrow_down,
                  size: arrow,
                  color: !enabled
                      ? colors.fg.disabled
                      : colors.fg.neutralSubtle,
                ),
              ),
          ],
        );
      },
    );
  }
}

/// Reveals a group label or sub-items over the official 200ms and removes them
/// from the tree once closed.
class _SeedSideNavPanel extends StatefulWidget {
  const _SeedSideNavPanel({required this.expanded, required this.child});
  final bool expanded;
  final Widget child;

  @override
  State<_SeedSideNavPanel> createState() => _SeedSideNavPanelState();
}

class _SeedSideNavPanelState extends State<_SeedSideNavPanel>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 200),
    value: widget.expanded ? 1 : 0,
  );
  late final Animation<double> _size = CurvedAnimation(
    parent: _controller,
    curve: Curves.easeInOut,
  );

  @override
  void didUpdateWidget(_SeedSideNavPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.expanded == oldWidget.expanded) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.value = widget.expanded ? 1 : 0;
    } else if (widget.expanded) {
      _controller.forward();
    } else {
      _controller.reverse();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _controller,
    builder: (context, child) => _controller.isDismissed
        ? const SizedBox.shrink()
        : SizeTransition(
            sizeFactor: _size,
            alignment: AlignmentDirectional.topStart,
            child: child,
          ),
    child: widget.child,
  );
}

/// The item's own background: 44px tall with the official current and pressed
/// colors, inset from the panel by its parent's padding.
class _SeedSideNavItemSurface extends StatelessWidget {
  const _SeedSideNavItemSurface({
    required this.selected,
    required this.engaged,
    required this.child,
    this.padding,
    this.alignment,
  });
  final bool selected, engaged;
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final AlignmentGeometry? alignment;

  @override
  Widget build(BuildContext context) {
    final colors = context.seedColor;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      constraints: const BoxConstraints(minHeight: 44),
      padding: padding,
      alignment: alignment,
      decoration: BoxDecoration(
        color: selected
            ? (engaged
                  ? colors.bg.transparentSelectedPressed
                  : colors.bg.transparentSelected)
            : (engaged ? colors.bg.transparentPressed : colors.bg.transparent),
        borderRadius: SeedBorderRadius.r2_5,
      ),
      child: child,
    );
  }
}
