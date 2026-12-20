@TestOn('vm')
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:seed_design_example/stackflow_spa/spa_paths.dart';

import '../../tool/prepare_showcase_pages.dart' as pages;

void main() {
  test('Pages artifact includes the app shell for registered paths', () {
    final web = Directory.systemTemp.createTempSync('showcase-pages-');
    addTearDown(() => web.deleteSync(recursive: true));
    const shell = '<base href="/seed_design/">';
    File('${web.path}/index.html').writeAsStringSync(shell);

    pages.main([web.path]);

    for (final path in spaActivityPaths.values.where(
      (path) => path != '/404',
    )) {
      final route = path == '/' ? '' : path;
      final index = File('${web.path}$route/index.html');
      expect(index.readAsStringSync(), shell, reason: path);
    }

    for (final path in ['/404', '/demo', '/demo/no-such-page']) {
      expect(File('${web.path}$path/index.html').existsSync(), isFalse);
    }
    expect(File('${web.path}/404.html').readAsStringSync(), shell);
  });
}
