import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';

Widget restorableApp(Widget child, {Locale locale = const Locale('en')}) =>
    MaterialApp(
      restorationScopeId: 'app',
      locale: locale,
      supportedLocales: const [Locale('en'), Locale('ko')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: ThemeData().withSeedDesign(),
      home: Scaffold(
        body: Center(child: SizedBox(width: 360, child: child)),
      ),
    );
