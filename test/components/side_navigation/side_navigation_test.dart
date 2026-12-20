import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';

import '../../support/seed_test_fonts.dart';
import '../../support/seed_test_host.dart';

void main() {
  group('Items and collapsed flyouts', () {
    setUpAll(loadSeedTestFonts);
    Widget nav({bool collapsed = false}) => SizedBox(
      height: 500,
      child: SeedSideNavigation(
        isCollapsed: collapsed,
        onCollapsedChanged: (_) {},
        groups: [
          SeedSideNavGroup(
            label: 'Group',
            items: [
              SeedSideNavItem(
                id: 'parent',
                label: 'Parent',
                icon: Icons.settings,
                subItems: [SeedSideNavSubItem(id: 'child', label: 'Child')],
              ),
            ],
          ),
        ],
      ),
    );

    testWidgets('completed collapse resets manually opened groups', (
      tester,
    ) async {
      await tester.pumpWidget(fontApp(nav()));
      await tester.tap(find.text('Parent'));
      await tester.pumpAndSettle();
      expect(find.text('Child'), findsOneWidget);
      await tester.pumpWidget(fontApp(nav(collapsed: true)));
      await tester.pumpAndSettle();
      await tester.pumpWidget(fontApp(nav()));
      await tester.pumpAndSettle();
      expect(find.text('Child'), findsNothing);
    });

    testWidgets(
      'collapsed transparent navigation keeps a custom header and empty group',
      (tester) async {
        var taps = 0;
        await tester.pumpWidget(
          fontApp(
            SeedSideNavigation(
              collapsed: true,
              tone: SeedSideNavTone.transparent,
              header: GestureDetector(
                onTap: () => taps++,
                child: const Icon(Icons.work),
              ),
              groups: const [
                SeedSideNavGroup(
                  items: [
                    SeedSideNavItem(
                      id: 'empty',
                      label: 'Empty',
                      icon: Icons.star,
                      subItems: [],
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
        await tester.tap(find.byIcon(Icons.work));
        expect(taps, 1);
        expect(find.byType(SeedScrollFog), findsNothing);
        expect(
          tester.widget<ShaderMask>(find.byType(ShaderMask)).blendMode,
          BlendMode.dstIn,
        );
        await tester.tap(find.byIcon(Icons.star));
        await tester.pumpAndSettle();
        expect(find.text('Empty'), findsOneWidget);
      },
    );

    testWidgets('sub items animate open and leave the tree when closed', (
      tester,
    ) async {
      await tester.pumpWidget(fontApp(nav()));
      expect(find.text('Child'), findsNothing);
      await tester.tap(find.text('Parent'));
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('Child'), findsOneWidget);
      expect(find.byIcon(Icons.keyboard_arrow_up), findsNothing);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Parent'));
      await tester.pumpAndSettle();
      expect(find.text('Child'), findsNothing);
    });

    testWidgets('a collapsed flyout shows its label without a tooltip', (
      tester,
    ) async {
      await tester.pumpWidget(
        fontApp(
          SizedBox(
            height: 500,
            child: SeedSideNavigation(
              isCollapsed: true,
              groups: [
                SeedSideNavGroup(
                  items: [
                    SeedSideNavItem(
                      id: 'parent',
                      label: 'Parent',
                      icon: Icons.settings,
                      subItems: [
                        SeedSideNavSubItem(id: 'child', label: 'Child'),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
      expect(find.byType(SeedHelpBubbleTooltip), findsNothing);
      await tester.tap(find.byIcon(Icons.settings));
      await tester.pumpAndSettle();
      expect(find.text('Parent'), findsOneWidget);
      expect(find.text('Child'), findsOneWidget);
    });

    testWidgets('collapsed flyout waits until the width transition ends', (
      tester,
    ) async {
      await tester.pumpWidget(fontApp(nav()));
      await tester.pumpWidget(fontApp(nav(collapsed: true)));
      await tester.pump(const Duration(milliseconds: 100));

      await tester.tap(find.byIcon(Icons.settings));
      await tester.pump(const Duration(milliseconds: 90));
      expect(find.byType(SeedNavigationMenuTrigger), findsNothing);
      expect(find.text('Child'), findsNothing);

      await tester.pumpAndSettle();
      expect(find.text('Child'), findsNothing);
      await tester.tap(find.byIcon(Icons.settings));
      await tester.pumpAndSettle();
      expect(find.text('Child'), findsOneWidget);
    });

    testWidgets('reduced motion makes the collapsed flyout available at once', (
      tester,
    ) async {
      Widget koreanAppCentered(bool collapsed) => fontApp(
        MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: nav(collapsed: collapsed),
        ),
      );

      await tester.pumpWidget(koreanAppCentered(false));
      await tester.pumpWidget(koreanAppCentered(true));
      expect(find.byType(SeedNavigationMenuTrigger), findsOneWidget);
      await tester.tap(find.byIcon(Icons.settings));
      await tester.pumpAndSettle();
      expect(find.text('Child'), findsOneWidget);
    });

    testWidgets('hover starts the flyout delay after collapse settles', (
      tester,
    ) async {
      Widget koreanAppCentered(bool collapsed) => fontApp(
        Align(
          alignment: Alignment.centerLeft,
          child: nav(collapsed: collapsed),
        ),
      );

      await tester.pumpWidget(koreanAppCentered(false));
      await tester.pumpWidget(koreanAppCentered(true));
      await tester.pump(const Duration(milliseconds: 100));
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(
        location: tester.getCenter(find.byIcon(Icons.settings)),
      );
      addTearDown(mouse.removePointer);

      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 190));
      expect(find.text('Child'), findsNothing);
      await tester.pump(const Duration(milliseconds: 20));
      await tester.pumpAndSettle();
      expect(find.text('Child'), findsOneWidget);
    });

    // Regression: the collapsed flyout could be hovered open only once; on
    // later hovers it closed one frame after opening. 16ms frames expose it.
    testWidgets('collapsed flyout reopens on every hover', (tester) async {
      Future<void> frames(int ms) async {
        for (var i = 0; i < ms ~/ 16; i++) {
          await tester.pump(const Duration(milliseconds: 16));
        }
      }

      await tester.pumpWidget(
        fontApp(
          Align(alignment: Alignment.centerLeft, child: nav(collapsed: true)),
        ),
      );
      await tester.pumpAndSettle();
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: const Offset(700, 580));
      addTearDown(mouse.removePointer);
      for (var round = 1; round <= 3; round++) {
        await mouse.moveTo(tester.getCenter(find.byIcon(Icons.settings)));
        await frames(300);
        expect(find.text('Child'), findsOneWidget, reason: 'round $round');
        await frames(1000);
        expect(find.text('Child'), findsOneWidget, reason: 'round $round');
        await mouse.moveTo(const Offset(700, 580));
        await frames(800);
        expect(find.text('Child'), findsNothing, reason: 'round $round');
      }
    });

    testWidgets('a collapsed flyout stays open on an eligible parent update', (
      tester,
    ) async {
      Widget navigation(String label) => _collapsedNavigation([
        SeedSideNavItem(
          id: 'parent',
          label: 'Parent',
          icon: Icons.star,
          subItems: [SeedSideNavSubItem(id: 'child', label: label)],
        ),
      ]);
      await tester.pumpWidget(navigation('Child'));
      await tester.tap(find.byIcon(Icons.star));
      await tester.pumpAndSettle();
      expect(find.text('Child'), findsOneWidget);

      await tester.pumpWidget(navigation('Updated child'));
      await tester.pumpAndSettle();
      expect(find.text('Child'), findsNothing);
      expect(find.text('Updated child'), findsOneWidget);
    });

    const children = [SeedSideNavSubItem(id: 'child', label: 'Child')];
    const parent = SeedSideNavItem(
      id: 'parent',
      label: 'Parent',
      icon: Icons.star,
      subItems: children,
    );
    const changes = <String, List<SeedSideNavItem>>{
      'removed': [],
      'without children': [
        SeedSideNavItem(
          id: 'parent',
          label: 'Parent',
          icon: Icons.star,
          subItems: [],
        ),
      ],
      'disabled': [
        SeedSideNavItem(
          id: 'parent',
          label: 'Parent',
          icon: Icons.star,
          subItems: children,
          disabled: true,
        ),
      ],
    };
    for (final change in changes.entries) {
      testWidgets(
        'a collapsed flyout is cleared when its parent is ${change.key}',
        (tester) async {
          await tester.pumpWidget(_collapsedNavigation(const [parent]));
          await tester.tap(find.byIcon(Icons.star));
          await tester.pumpAndSettle();
          expect(find.text('Child'), findsOneWidget);

          await tester.pumpWidget(_collapsedNavigation(change.value));
          await tester.pumpAndSettle();
          expect(find.text('Child'), findsNothing);

          await tester.pumpWidget(_collapsedNavigation(const [parent]));
          await tester.pumpAndSettle();
          expect(find.text('Child'), findsNothing);

          await tester.tap(find.byIcon(Icons.star));
          await tester.pumpAndSettle();
          expect(find.text('Child'), findsOneWidget);
        },
      );
    }
  });

  group('Current item and enabled state', () {
    setUpAll(loadSeedTestFonts);

    const groups = [
      SeedSideNavGroup(
        label: 'Group',
        items: [
          SeedSideNavItem(id: 'a', label: 'Alpha', icon: Icons.home),
          SeedSideNavItem(id: 'b', label: 'Beta', icon: Icons.star),
          SeedSideNavItem(
            id: 'long',
            label: 'A very very very very very very very long navigation label',
            icon: Icons.abc,
          ),
          SeedSideNavItem(
            id: 'p',
            label: 'Parent',
            icon: Icons.folder,
            subItems: [SeedSideNavSubItem(id: 'c', label: 'Child')],
          ),
        ],
      ),
    ];

    Finder selectedSurface(WidgetTester tester) {
      final colors = tester.element(find.byType(SeedSideNavigation)).seedColor;
      return find.byWidgetPredicate(
        (widget) =>
            widget is AnimatedContainer &&
            (widget.decoration as BoxDecoration?)?.color ==
                colors.bg.transparentSelected,
      );
    }

    testWidgets('collapsed SideNavigation shows the current item', (
      tester,
    ) async {
      await tester.pumpWidget(
        fontApp(
          const SizedBox(
            height: 700,
            child: SeedSideNavigation(
              groups: groups,
              selectedId: 'a',
              collapsed: true,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(selectedSurface(tester), findsOneWidget);
      final colors = tester.element(find.byType(SeedSideNavigation)).seedColor;
      expect(
        tester.widget<Icon>(find.byIcon(Icons.home)).color,
        colors.fg.neutral,
      );
      expect(
        tester.widget<Icon>(find.byIcon(Icons.star)).color,
        SeedPalette.gray600Light,
      );
    });

    testWidgets('collapsed parent is current when a child is selected', (
      tester,
    ) async {
      await tester.pumpWidget(
        fontApp(
          const SizedBox(
            height: 700,
            child: SeedSideNavigation(
              groups: groups,
              selectedId: 'c',
              collapsed: true,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(selectedSurface(tester), findsOneWidget);
    });

    testWidgets('SideNavigation rebuild keeps a user-closed parent closed', (
      tester,
    ) async {
      late StateSetter rebuild;
      var selected = 'c';
      await tester.pumpWidget(
        fontApp(
          StatefulBuilder(
            builder: (context, setState) {
              rebuild = setState;
              return SizedBox(
                height: 700,
                child: SeedSideNavigation(groups: groups, selectedId: selected),
              );
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Child'), findsOneWidget);
      await tester.tap(find.text('Parent'));
      await tester.pumpAndSettle();
      expect(find.text('Child'), findsNothing);
      rebuild(() {});
      await tester.pumpAndSettle();
      expect(find.text('Child'), findsNothing);
      // Selecting the child anew still reveals it.
      rebuild(() => selected = 'a');
      await tester.pumpAndSettle();
      rebuild(() => selected = 'c');
      await tester.pumpAndSettle();
      expect(find.text('Child'), findsOneWidget);
    });

    testWidgets('both item types honor the enabled and disabled flags', (
      tester,
    ) async {
      for (final enabled in [true, false]) {
        for (final disabled in [true, false]) {
          final activations = <String>[];
          await tester.pumpWidget(
            seedAppSized(
              SeedSideNavigation(
                groups: [
                  SeedSideNavGroup(
                    items: [
                      SeedSideNavItem(
                        id: 'item',
                        label: 'Item',
                        enabled: enabled,
                        disabled: disabled,
                        onTap: () => activations.add('item'),
                      ),
                      SeedSideNavItem(
                        id: 'parent',
                        label: 'Parent',
                        defaultOpen: true,
                        subItems: [
                          SeedSideNavSubItem(
                            id: 'child',
                            label: 'Child',
                            enabled: enabled,
                            disabled: disabled,
                            onTap: () => activations.add('child'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
          await tester.pumpAndSettle();
          await tester.tap(find.text('Item'));
          await tester.tap(find.text('Child'));
          await tester.pumpAndSettle();
          expect(
            activations,
            enabled && !disabled ? ['item', 'child'] : isEmpty,
            reason: 'enabled: $enabled, disabled: $disabled',
          );
        }
      }
    });
  });

  group('Expansion and visibility', () {
    testWidgets('a removed and reintroduced item starts from its default', (
      tester,
    ) async {
      late StateSetter rebuild;
      var present = true;
      await tester.pumpWidget(
        koreanAppCentered(
          StatefulBuilder(
            builder: (context, setState) {
              rebuild = setState;
              return navigationWithItem(present);
            },
          ),
        ),
      );
      await tester.tap(find.text('Parent'));
      await tester.pumpAndSettle();
      expect(find.text('Child'), findsOneWidget);
      rebuild(() => present = false);
      await tester.pumpAndSettle();
      rebuild(() => present = true);
      await tester.pumpAndSettle();
      expect(find.text('Child'), findsNothing);
    });

    testWidgets(
      'collapsed navigation exposes children to pointer and keyboard',
      (tester) async {
        var selected = false;
        await tester.pumpWidget(
          koreanAppCentered(
            SeedSideNavigation(
              isCollapsed: true,
              groups: [
                SeedSideNavGroup(
                  items: [
                    SeedSideNavItem(
                      id: 'parent',
                      label: 'Parent',
                      icon: Icons.settings,
                      subItems: [
                        SeedSideNavSubItem(
                          id: 'child',
                          label: 'Child',
                          onTap: () => selected = true,
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
        await tester.tap(find.byIcon(Icons.settings));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Child'));
        await tester.pumpAndSettle();
        expect(selected, isTrue);
        selected = false;
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
        expect(find.text('Child'), findsOneWidget);
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
        expect(selected, isTrue);
      },
    );

    testWidgets('expanding a navigation parent does not navigate', (
      tester,
    ) async {
      var calls = 0;
      await tester.pumpWidget(
        koreanAppCentered(navigation(onParent: () => calls++)),
      );
      await tester.tap(find.text('Parent'));
      await tester.pumpAndSettle();
      expect(find.text('Child'), findsOneWidget);
      expect(calls, 0);
    });

    testWidgets(
      'active navigation child is visible initially and after update',
      (tester) async {
        await tester.pumpWidget(
          koreanAppCentered(navigation(selectedId: 'child')),
        );
        expect(find.text('Child'), findsOneWidget);
        await tester.pumpWidget(koreanAppCentered(navigation()));
        await tester.tap(find.text('Parent'));
        await tester.pumpAndSettle();
        expect(find.text('Child'), findsNothing);
        await tester.pumpWidget(
          koreanAppCentered(navigation(selectedId: 'child')),
        );
        expect(find.text('Child'), findsOneWidget);
      },
    );

    testWidgets('a late group reveals the already selected child', (
      tester,
    ) async {
      final openChanges = <bool>[];

      Widget sidebar({required bool loaded}) => koreanAppCentered(
        SeedSideNavigation(
          selectedId: 'child',
          groups: [
            if (loaded)
              SeedSideNavGroup(
                items: [
                  SeedSideNavItem(
                    id: 'parent',
                    label: 'Parent',
                    onOpenChange: openChanges.add,
                    subItems: const [
                      SeedSideNavSubItem(id: 'child', label: 'Child'),
                    ],
                  ),
                ],
              ),
          ],
        ),
      );

      await tester.pumpWidget(sidebar(loaded: false));
      expect(find.text('Child'), findsNothing);
      await tester.pumpWidget(sidebar(loaded: true));
      await tester.pumpAndSettle();
      final child = find.text('Child').hitTestable();
      expect(child, findsOneWidget);
      final semantics = tester.ensureSemantics();
      try {
        await tester.pump();
        expect(
          tester.getSemantics(child),
          isSemantics(hasSelectedState: true, isSelected: true),
        );
      } finally {
        semantics.dispose();
      }
      expect(openChanges, isEmpty);
    });

    testWidgets('late children preserve manual and controlled expansion', (
      tester,
    ) async {
      const manual = SeedSideNavSubItem(
        id: 'manual-child',
        label: 'Manual child',
      );
      const controlled = SeedSideNavSubItem(
        id: 'controlled-child',
        label: 'Controlled child',
      );
      const current = SeedSideNavSubItem(id: 'child', label: 'Child');
      final controlledChanges = <bool>[];

      Widget sidebar({
        required String selected,
        String? currentParent,
        bool open = false,
      }) => koreanAppCentered(
        SeedSideNavigation(
          selectedId: selected,
          groups: [
            SeedSideNavGroup(
              items: [
                SeedSideNavItem(
                  id: 'existing',
                  label: 'Existing',
                  subItems: [if (currentParent == 'existing') current],
                ),
                SeedSideNavItem(
                  id: 'manual',
                  label: 'Manual',
                  defaultOpen: true,
                  subItems: [manual, if (currentParent == 'manual') current],
                ),
                SeedSideNavItem(
                  id: 'controlled',
                  label: 'Controlled',
                  open: open,
                  onOpenChange: controlledChanges.add,
                  subItems: [
                    controlled,
                    if (currentParent == 'controlled') current,
                  ],
                ),
              ],
            ),
          ],
        ),
      );

      await tester.pumpWidget(sidebar(selected: 'child'));
      expect(find.text('Manual child'), findsOneWidget);
      await tester.tap(find.text('Manual'));
      await tester.pumpAndSettle();

      await tester.pumpWidget(
        sidebar(selected: 'child', currentParent: 'existing'),
      );
      await tester.pumpAndSettle();
      expect(find.text('Child').hitTestable(), findsOneWidget);
      expect(find.text('Manual child'), findsNothing);

      await tester.pumpWidget(
        sidebar(selected: 'child', currentParent: 'manual'),
      );
      await tester.pumpAndSettle();
      expect(find.text('Child'), findsNothing);
      expect(find.text('Manual child'), findsNothing);

      await tester.pumpWidget(
        sidebar(selected: 'manual-child', currentParent: 'manual'),
      );
      await tester.pumpAndSettle();
      expect(find.text('Child').hitTestable(), findsOneWidget);
      expect(find.text('Manual child').hitTestable(), findsOneWidget);

      await tester.pumpWidget(sidebar(selected: 'child'));
      await tester.pumpWidget(
        sidebar(selected: 'child', currentParent: 'controlled'),
      );
      await tester.pumpAndSettle();
      expect(find.text('Child'), findsNothing);
      expect(controlledChanges, isEmpty);

      await tester.tap(find.text('Controlled'));
      await tester.pumpAndSettle();
      expect(controlledChanges, [true]);
      expect(find.text('Controlled child'), findsNothing);
      await tester.pumpWidget(
        sidebar(selected: 'child', currentParent: 'controlled', open: true),
      );
      await tester.pumpAndSettle();
      expect(find.text('Child').hitTestable(), findsOneWidget);
      expect(find.text('Controlled child').hitTestable(), findsOneWidget);
      expect(controlledChanges, [true]);
    });
  });

  group('Default-open items and collapsed submenu', () {
    Widget host(Widget child) => MaterialApp(
      theme: SeedThemeData.light().toThemeData(),
      home: Scaffold(body: SizedBox(height: 500, child: child)),
    );
    testWidgets(
      'new default-open item opens and existing manual state survives',
      (tester) async {
        late StateSetter update;
        var added = false;
        await tester.pumpWidget(
          host(
            StatefulBuilder(
              builder: (context, setState) {
                update = setState;
                return SeedSideNavigation(
                  groups: [
                    SeedSideNavGroup(
                      items: [
                        const SeedSideNavItem(
                          id: 'existing',
                          label: 'Existing',
                          defaultOpen: true,
                          subItems: [
                            SeedSideNavSubItem(id: 'old', label: 'Old child'),
                          ],
                        ),
                        if (added)
                          const SeedSideNavItem(
                            id: 'new',
                            label: 'New',
                            defaultOpen: true,
                            subItems: [
                              SeedSideNavSubItem(
                                id: 'new-child',
                                label: 'New child',
                              ),
                            ],
                          ),
                      ],
                    ),
                  ],
                );
              },
            ),
          ),
        );
        expect(find.text('Old child'), findsOneWidget);
        await tester.tap(find.text('Existing'));
        await tester.pumpAndSettle();
        expect(find.text('Old child'), findsNothing);
        update(() => added = true);
        await tester.pumpAndSettle();
        expect(find.text('New child'), findsOneWidget);
        expect(find.text('Old child'), findsNothing);
      },
    );

    testWidgets('collapsed submenu retains enabled status and badge', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(
        host(
          const SeedSideNavigation(
            collapsed: true,
            groups: [
              SeedSideNavGroup(
                items: [
                  SeedSideNavItem(
                    id: 'parent',
                    label: 'Parent',
                    icon: Icons.settings,
                    subItems: [
                      SeedSideNavSubItem(
                        id: 'child',
                        label: 'Child',
                        badge: 'New',
                      ),
                      SeedSideNavSubItem(
                        id: 'disabled',
                        label: 'Disabled',
                        disabled: true,
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
      );
      await tester.tap(find.byIcon(Icons.settings));
      await tester.pumpAndSettle();
      // The flyout is a SeedNavigationMenu disclosure; check the public
      // semantics instead of its internal widgets.
      expect(
        tester.getSemantics(find.text('Child')),
        isSemantics(isEnabled: true, hasEnabledState: true),
      );
      expect(
        tester.getSemantics(find.text('Disabled')),
        isSemantics(isEnabled: false, hasEnabledState: true),
      );
      expect(find.text('New'), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('New')), findsWidgets);
      semantics.dispose();
    });
  });

  group('Keyboard focus after reordering', () {
    testWidgets('Enter keeps the focused destination after item reorder', (
      tester,
    ) async {
      final activations = <String>[];
      Widget sidebar(List<String> ids) => seedApp(
        SeedSideNavigation(
          groups: [
            SeedSideNavGroup(
              items: [
                for (final id in ids)
                  SeedSideNavItem(
                    id: id,
                    label: id,
                    onTap: () => activations.add(id),
                  ),
              ],
            ),
          ],
        ),
      );

      await tester.pumpWidget(sidebar(['a', 'b', 'c']));
      await tester.tap(find.text('b'), kind: PointerDeviceKind.mouse);
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      expect(activations, ['b', 'b']);
      activations.clear();

      await tester.pumpWidget(sidebar(['c', 'a', 'b']));
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      expect(activations, ['b']);
    });

    for (final collapsed in [false, true]) {
      final submenu = collapsed ? 'flyout' : 'expanded panel';
      testWidgets(
        'Enter keeps the focused destination after $submenu reorder',
        (tester) async {
          final activations = <String>[];
          Widget sidebar(List<String> ids) => seedAppTopLeft(
            SeedSideNavigation(
              collapsed: collapsed,
              groups: [
                SeedSideNavGroup(
                  items: [
                    SeedSideNavItem(
                      id: 'parent',
                      label: 'Parent',
                      defaultOpen: true,
                      subItems: [
                        for (final id in ids)
                          SeedSideNavSubItem(
                            id: id,
                            label: id,
                            onTap: () => activations.add(id),
                          ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          );

          await tester.pumpWidget(sidebar(['a', 'b', 'c']));
          if (collapsed) {
            await tester.sendKeyEvent(LogicalKeyboardKey.tab);
            await tester.pump();
            await tester.sendKeyEvent(LogicalKeyboardKey.enter);
            await tester.pumpAndSettle();
            expect(find.text('b').hitTestable(), findsOneWidget);
            await tester.sendKeyEvent(LogicalKeyboardKey.tab);
            await tester.pump();
            expect(
              FocusManager.instance.primaryFocus?.context
                  ?.findAncestorWidgetOfExactType<SeedNavigationMenuItem>()
                  ?.label,
              'b',
            );
          } else {
            await tester.tap(find.text('b'), kind: PointerDeviceKind.mouse);
            await tester.pumpAndSettle();
            await tester.sendKeyEvent(LogicalKeyboardKey.enter);
            expect(activations, ['b', 'b']);
            activations.clear();
          }

          await tester.pumpWidget(sidebar(['c', 'a', 'b']));
          await tester.pumpAndSettle();
          await tester.sendKeyEvent(LogicalKeyboardKey.enter);
          expect(activations, ['b']);
        },
      );
    }
  });

  group('Provider, inset and collapse state', () {
    const groups = [
      SeedSideNavGroup(
        items: [SeedSideNavItem(id: 'home', label: 'Home', icon: Icons.home)],
      ),
    ];

    Widget app(Widget child) => MaterialApp(
      theme: SeedThemeData.light().toThemeData(),
      home: Scaffold(body: child),
    );

    testWidgets('a control in the inset toggles the navigation', (
      tester,
    ) async {
      final changes = <bool>[];
      await tester.pumpWidget(
        app(
          SeedSideNavigationProvider(
            onCollapsedChange: changes.add,
            child: Row(
              children: [
                const SeedSideNavigation(groups: groups),
                SeedSideNavigationInset(
                  child: Builder(
                    builder: (context) {
                      final nav = SeedSideNavigationProvider.of(context);
                      return TextButton(
                        onPressed: nav.toggle,
                        child: Text(nav.collapsed ? 'expand' : 'collapse'),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      expect(tester.getSize(find.byType(SeedSideNavigation)).width, 240);
      // The inset takes the rest of the row.
      expect(
        tester.getSize(find.byType(SeedSideNavigationInset)).width,
        800 - 240,
      );

      await tester.tap(find.text('collapse'));
      await tester.pumpAndSettle();
      expect(changes, [true]);
      expect(find.text('expand'), findsOneWidget);
      expect(tester.getSize(find.byType(SeedSideNavigation)).width, 56);

      await tester.tap(find.text('expand'));
      await tester.pumpAndSettle();
      expect(changes, [true, false]);
      expect(tester.getSize(find.byType(SeedSideNavigation)).width, 240);
    });

    testWidgets('a controlled provider only reports the request', (
      tester,
    ) async {
      final changes = <bool>[];
      late SeedSideNavigationContextValue nav;
      await tester.pumpWidget(
        app(
          SeedSideNavigationProvider(
            collapsed: false,
            onCollapsedChange: changes.add,
            child: Row(
              children: [
                const SeedSideNavigation(groups: groups),
                Builder(
                  builder: (context) {
                    nav = SeedSideNavigationProvider.of(context);
                    return const SizedBox();
                  },
                ),
              ],
            ),
          ),
        ),
      );
      nav.setCollapsed(true);
      await tester.pumpAndSettle();
      expect(changes, [true]);
      expect(nav.collapsed, isFalse);
      expect(tester.getSize(find.byType(SeedSideNavigation)).width, 240);
    });

    testWidgets("the navigation's own collapsed wins over the provider", (
      tester,
    ) async {
      await tester.pumpWidget(
        app(
          const SeedSideNavigationProvider(
            defaultCollapsed: false,
            child: Row(
              children: [SeedSideNavigation(groups: groups, collapsed: true)],
            ),
          ),
        ),
      );
      expect(tester.getSize(find.byType(SeedSideNavigation)).width, 56);
    });

    testWidgets('the header reads the state without a provider', (
      tester,
    ) async {
      await tester.pumpWidget(
        app(
          Row(
            children: [
              SeedSideNavigation(
                groups: groups,
                showCollapseButton: true,
                footer: Builder(
                  builder: (context) => Text(
                    SeedSideNavigationProvider.of(context).collapsed
                        ? 'footer:collapsed'
                        : 'footer:expanded',
                  ),
                ),
              ),
            ],
          ),
        ),
      );
      expect(find.text('footer:expanded'), findsOneWidget);
      expect(
        SeedSideNavigationProvider.maybeOf(
          tester.element(find.byType(SeedSideNavigation)),
        ),
        isNull,
      );
    });

    testWidgets('footer sees the actual width transition in both directions', (
      tester,
    ) async {
      late SeedSideNavigationContextValue state;
      final footer = Builder(
        builder: (context) {
          state = SeedSideNavigationProvider.of(context);
          return const SizedBox(height: 32);
        },
      );
      Future<void> show(
        bool collapsed, {
        bool reduce = false,
        double width = 240,
      }) => tester.pumpWidget(
        app(
          MediaQuery(
            data: MediaQueryData(disableAnimations: reduce),
            child: Row(
              children: [
                SeedSideNavigation(
                  groups: groups,
                  collapsed: collapsed,
                  width: width,
                  footer: footer,
                ),
              ],
            ),
          ),
        ),
      );
      double measured() =>
          tester.getSize(find.byType(SeedSideNavigation)).width;
      await show(true);
      expect(state.collapsed, isTrue);
      expect(state.transitioning, isFalse);
      expect(measured(), 56);
      await show(false);
      expect(state.collapsed, isFalse);
      expect(state.transitioning, isTrue);
      await tester.pump(const Duration(milliseconds: 100));
      final mid = measured();
      expect(mid, inExclusiveRange(56, 240));
      await show(true);
      expect(state.collapsed, isTrue);
      expect(state.transitioning, isTrue);
      expect(measured(), mid);
      await tester.pumpAndSettle();
      expect(state.transitioning, isFalse);
      expect(measured(), 56);

      // Reverse before the next animation tick, already at the destination.
      await show(false);
      await show(true);
      expect(state.transitioning, isFalse);
      expect(measured(), 56);
      await show(false, width: 56);
      expect(state.transitioning, isFalse);
      await show(false, reduce: true);
      expect(measured(), 240);
      await show(true);
      await tester.pump(const Duration(milliseconds: 60));
      expect(state.transitioning, isTrue);
      await show(true, reduce: true);
      expect(state.transitioning, isFalse);
      expect(measured(), 56);
      await show(true);
      expect(state.transitioning, isFalse);
    });

    testWidgets('the provider tracks participating roots after layout', (
      tester,
    ) async {
      late SeedSideNavigationContextValue state;
      final sibling = Builder(
        builder: (context) {
          state = SeedSideNavigationProvider.of(context);
          return const SizedBox();
        },
      );
      Future<void> show(bool collapsed, {int count = 1, bool? override}) async {
        await tester.pumpWidget(
          app(
            SeedSideNavigationProvider(
              collapsed: collapsed,
              child: Row(
                children: [
                  sibling,
                  for (var i = 0; i < count; i++)
                    SeedSideNavigation(
                      groups: groups,
                      collapsed: override,
                      semanticsLabel: 'Navigation $i',
                    ),
                ],
              ),
            ),
          ),
        );
        await tester.pump();
      }

      await show(false, count: 0);
      await show(true, count: 0);
      expect(state.transitioning, isFalse);
      await show(true, count: 2);
      expect(find.bySemanticsLabel('Navigation 0'), findsOneWidget);
      expect(find.bySemanticsLabel('Navigation 1'), findsOneWidget);
      expect(state.transitioning, isFalse);
      await show(false, count: 2);
      expect(state.transitioning, isTrue);
      await tester.pump(const Duration(milliseconds: 70));
      await show(false);
      expect(state.transitioning, isTrue);
      await show(false, count: 0);
      expect(state.transitioning, isFalse);
      await show(true, override: false);
      await show(false, override: true);
      expect(state.transitioning, isFalse);
      await tester.pumpAndSettle();
      await show(true);
      await show(false);
      expect(state.transitioning, isTrue);
      await tester.pumpAndSettle();
      expect(state.transitioning, isFalse);
      state.toggle();
      await tester.pumpAndSettle();
      expect(state.collapsed, isFalse);
      expect(state.transitioning, isFalse);
    });

    testWidgets('narrow items contain long badges and keep their actions', (
      tester,
    ) async {
      var taps = 0;
      for (final width in [56.0, 92.0, 240.0]) {
        await tester.pumpWidget(
          app(
            Row(
              children: [
                SeedSideNavigation(
                  width: width,
                  groups: [
                    SeedSideNavGroup(
                      items: [
                        SeedSideNavItem(
                          id: 'parent',
                          label: 'Inbox',
                          badge: '9999999999999999999999999999',
                          icon: Icons.home,
                          defaultOpen: true,
                          subItems: [
                            SeedSideNavSubItem(
                              id: 'child',
                              label: 'Unread',
                              badge: '9999999999999999999999999999',
                              onTap: () => taps++,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await tester.tap(
          find
              .ancestor(
                of: find.text('Unread'),
                matching: find.byType(SeedPressable),
              )
              .first,
        );
        await tester.pumpAndSettle();
      }
      expect(taps, 3);
    });

    testWidgets('the inset scrolls tall content by default', (tester) async {
      await tester.pumpWidget(
        app(
          const Row(
            children: [
              SeedSideNavigation(groups: groups),
              SeedSideNavigationInset(child: SizedBox(height: 2000)),
            ],
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      expect(
        find.descendant(
          of: find.byType(SeedSideNavigationInset),
          matching: find.byType(SingleChildScrollView),
        ),
        findsOneWidget,
      );

      await tester.pumpWidget(
        app(
          Row(
            children: [
              const SeedSideNavigation(groups: groups),
              SeedSideNavigationInset(
                scrollable: false,
                child: ListView(children: const [SizedBox(height: 2000)]),
              ),
            ],
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      expect(
        tester
            .getSize(
              find.descendant(
                of: find.byType(SeedSideNavigationInset),
                matching: find.byType(ListView),
              ),
            )
            .height,
        600,
      );
    });

    for (final (name, hasProvider, readFromFooter, controlled) in [
      ('the provider', true, false, false),
      ('the standalone footer', false, true, false),
      ('the provider-backed footer', true, true, false),
      ('the controlled provider', true, false, true),
    ]) {
      testWidgets('same-frame toggles from $name', (tester) async {
        final changes = <bool>[];
        late SeedSideNavigationContextValue contextValue;
        final reader = Builder(
          builder: (context) {
            contextValue = SeedSideNavigationProvider.of(context);
            return const SizedBox.shrink();
          },
        );
        final sidebar = SeedSideNavigation(
          groups: const [],
          footer: readFromFooter ? reader : null,
          onCollapsedChange: hasProvider ? null : changes.add,
        );
        final row = Row(children: [sidebar, if (!readFromFooter) reader]);
        await tester.pumpWidget(
          seedApp(
            hasProvider
                ? SeedSideNavigationProvider(
                    collapsed: controlled ? false : null,
                    onCollapsedChange: changes.add,
                    child: row,
                  )
                : row,
          ),
        );
        expect(contextValue.collapsed, isFalse);
        expect(tester.getSize(find.byType(SeedSideNavigation)).width, 240);

        contextValue.toggle();
        contextValue.toggle();
        await tester.pumpAndSettle();

        expect(changes, controlled ? [true, true] : [true, false]);
        expect(contextValue.collapsed, isFalse);
        expect(tester.getSize(find.byType(SeedSideNavigation)).width, 240);
      });
    }
  });

  group('Directional layout', () {
    for (final direction in TextDirection.values) {
      final rtl = direction == TextDirection.rtl;
      Widget host(Widget child) => seedAppSized(
        Directionality(textDirection: direction, child: child),
        width: 320,
      );

      testWidgets('sidebar titles align at the start in ${direction.name}', (
        tester,
      ) async {
        await tester.pumpWidget(
          host(
            const Align(
              alignment: AlignmentDirectional.centerStart,
              child: SeedSideNavigation(
                groups: [
                  SeedSideNavGroup(
                    items: [
                      SeedSideNavItem(
                        id: 'parent',
                        label: 'Parent',
                        icon: Icons.star,
                        defaultOpen: true,
                        subItems: [
                          SeedSideNavSubItem(
                            id: 'child',
                            label: 'Child',
                            badge: 'New',
                          ),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );

        Rect itemBounds(Finder label) => tester.getRect(
          find.ancestor(of: label, matching: find.byType(SeedPressable)),
        );
        double startInset(Rect bounds, Rect title) =>
            rtl ? bounds.right - title.right : title.left - bounds.left;

        final parentLabel = find.text('Parent');
        final childLabel = find.text('Child');
        final parentBounds = itemBounds(parentLabel);
        final childBounds = itemBounds(childLabel);
        final parent = tester.getRect(parentLabel);
        final child = tester.getRect(childLabel);
        final badge = tester.getRect(find.byType(SeedBadge));
        expect(startInset(parentBounds, parent), 40);
        expect(startInset(childBounds, child), 40);
        expect(
          rtl ? child.right : child.left,
          rtl ? parent.right : parent.left,
        );
        expect(
          rtl ? badge.left - childBounds.left : childBounds.right - badge.right,
          12,
        );
      });
    }
  });

  testWidgets(
    'Tab visits the sidebar in order above its fade before the content',
    (tester) async {
      const count = 18;
      Widget button(String name) =>
          TextButton(onPressed: () {}, child: Text(name));
      await tester.pumpWidget(
        seedAppCentered(
          SizedBox(
            height: 320,
            child: Row(
              children: [
                SeedSideNavigation(
                  header: button('Header'),
                  footer: button('Footer'),
                  groups: [
                    for (var i = 0; i < count; i += 3)
                      SeedSideNavGroup(
                        items: [
                          for (var j = i; j < i + 3; j++)
                            SeedSideNavItem(id: '$j', label: 'Link $j'),
                        ],
                      ),
                  ],
                ),
                button('Main'),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final view = find.byType(Scrollable);
      final bounds = tester.getRect(view);
      final position = tester.state<ScrollableState>(view).position;

      Future<void> visit(String name, {bool reverse = false}) async {
        if (reverse) {
          await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
        }
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        if (reverse) await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
        await tester.pumpAndSettle();
        final focus = primaryFocus!;
        final control = find.byElementPredicate(
          (element) => element == focus.context,
        );
        expect(
          find.descendant(of: control, matching: find.text(name)),
          findsOneWidget,
          reason: name,
        );
        if (name.startsWith('Link')) {
          expect(
            focus.rect.top,
            greaterThanOrEqualTo(bounds.top),
            reason: name,
          );
          expect(
            focus.rect.bottom,
            lessThanOrEqualTo(bounds.bottom - 24),
            reason: name,
          );
        }
      }

      await visit('Header');
      for (var i = 0; i < count; i++) {
        await visit('Link $i');
      }
      await visit('Footer');
      await visit('Main');
      await visit('Footer', reverse: true);
      position.jumpTo(0);
      await tester.pumpAndSettle();
      for (var i = count - 1; i >= 0; i--) {
        await visit('Link $i', reverse: true);
      }
      await visit('Header', reverse: true);
      position.jumpTo(position.maxScrollExtent);
      await tester.pumpAndSettle();
      await visit('Link 0');
    },
  );

  group('Scroll divider', () {
    testWidgets('the scroll divider clears when content shrinks to the top', (
      tester,
    ) async {
      Widget sidebar(int count) => seedAppTopLeft(
        SizedBox(
          height: 300,
          child: SeedSideNavigation(
            groups: [
              SeedSideNavGroup(
                items: [
                  for (var i = 0; i < count; i++)
                    SeedSideNavItem(id: '$i', label: 'Destination $i'),
                ],
              ),
            ],
          ),
        ),
      );
      final divider = find.byType(SeedDivider);
      ScrollPosition position() =>
          tester.state<ScrollableState>(find.byType(Scrollable)).position;

      await tester.pumpWidget(sidebar(30));
      expect(divider, findsNothing);
      await tester.drag(find.byType(Scrollable), const Offset(0, -180));
      await tester.pumpAndSettle();
      expect(position().pixels, greaterThan(0));
      expect(divider, findsOneWidget);

      await tester.pumpWidget(sidebar(1));
      await tester.pumpAndSettle();
      expect(position().pixels, 0);
      expect(position().maxScrollExtent, 0);
      expect(divider, findsNothing);
    });
  });
}

SeedSideNavigation navigation({String? selectedId, VoidCallback? onParent}) =>
    SeedSideNavigation(
      selectedId: selectedId,
      groups: [
        SeedSideNavGroup(
          items: [
            SeedSideNavItem(
              id: 'parent',
              label: 'Parent',
              onTap: onParent,
              subItems: const [SeedSideNavSubItem(id: 'child', label: 'Child')],
            ),
          ],
        ),
      ],
    );

SeedSideNavigation navigationWithItem(bool present) => SeedSideNavigation(
  groups: [
    SeedSideNavGroup(
      items: present
          ? const [
              SeedSideNavItem(
                id: 'parent',
                label: 'Parent',
                subItems: [SeedSideNavSubItem(id: 'child', label: 'Child')],
              ),
            ]
          : const [],
    ),
  ],
);

Widget _collapsedNavigation(List<SeedSideNavItem> items) => seedAppTopLeft(
  SeedSideNavigation(collapsed: true, groups: [SeedSideNavGroup(items: items)]),
);
