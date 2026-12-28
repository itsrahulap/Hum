class PlayCounter {
  String? _id;
  Duration _last = Duration.zero;
  Duration _heard = Duration.zero;
  bool _counted = false;

  bool tick(String id, Duration at, Duration length) {
    final step = at - _last;
    _last = at;
    if (id != _id || (_counted && step.isNegative && at < const Duration(seconds: 2))) {
      _id = id;
      _heard = Duration.zero;
      _counted = false;
      return false;
    }
    if (_counted || step.isNegative || step > const Duration(seconds: 2)) return false;
    _heard += step;
    final half = length ~/ 2;
    const enough = Duration(seconds: 30);
    return _counted = _heard >= (half > Duration.zero && half < enough ? half : enough);
  }
}
