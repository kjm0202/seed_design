import 'package:flutter/animation.dart';

import '../../foundations/motion/seed_motion.dart';

/// A Dialog backdrop enters in d2, during the first half of the d4 route
/// entrance. The entire route exit already runs in d2.
CurvedAnimation createSeedDialogBarrierAnimation(Animation<double> parent) =>
    CurvedAnimation(
      parent: parent,
      curve: const Interval(0, 0.5, curve: SeedCurves.enter),
      reverseCurve: SeedCurves.exit.flipped,
    );
