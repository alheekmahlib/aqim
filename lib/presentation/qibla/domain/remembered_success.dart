/// Remembers the first time a check answers yes, so later calls skip it.
///
/// A failure is never remembered: whatever went wrong may be transient, so the
/// next call runs the check again.
class RememberedSuccess {
  /// Whether the check already answered yes.
  bool get isKnown => _succeeded;
  bool _succeeded = false;

  /// Runs [check] unless it already answered yes.
  Future<bool> run(Future<bool> Function() check) async {
    if (_succeeded) return true;
    final succeeded = await check();
    if (succeeded) _succeeded = true;
    return succeeded;
  }
}
