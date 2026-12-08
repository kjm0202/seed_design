import 'dart:io';

import 'package:seed_design_example/stackflow_spa/spa_paths.dart';

void main(List<String> arguments) {
  final web = Directory(arguments.isEmpty ? 'build/web' : arguments.single);
  final index = File('${web.path}/index.html');

  // GitHub Pages serves missing paths with this shell and an HTTP 404.
  index.copySync('${web.path}/404.html');

  for (final entry in spaActivityPaths.entries) {
    final route = entry.value;
    // The root already has an index. Leave the error activity to 404.html.
    if (route == '/' || entry.key == 'ActivityNotFound') continue;

    final directory = Directory('${web.path}$route');
    directory.createSync(recursive: true);
    index.copySync('${directory.path}/index.html');
  }
}
