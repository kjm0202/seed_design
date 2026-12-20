import 'dart:async';

import 'package:flutter/foundation.dart' show SynchronousFuture;
import 'package:flutter/painting.dart';

// Fail the stream the widget subscribed to, without starting a second decode.
class PendingThumbnail extends ImageProvider<PendingThumbnail> {
  final _frame = Completer<ImageInfo>();

  void fail() => _frame.completeError(StateError('Invalid thumbnail'));

  @override
  Future<PendingThumbnail> obtainKey(ImageConfiguration configuration) =>
      SynchronousFuture(this);

  @override
  ImageStreamCompleter loadImage(
    PendingThumbnail key,
    ImageDecoderCallback decode,
  ) => OneFrameImageStreamCompleter(_frame.future);
}
