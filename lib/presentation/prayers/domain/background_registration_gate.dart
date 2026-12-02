/// بوابة تسجيل استيقاظات الخلفية: تُقيَّم عند كل تفعيل (الموقع أو إشعارات
/// الصلاة) ولا تتذكّر إلا تسجيلًا ناجحًا. تقييم انتهى بلا تسجيل — الشرط غير
/// متحقق — يُنسى ليُعاد عند التفعيل التالي، وإلا بقي من فعّلها في الجلسة بلا
/// استيقاظات حتى الإقلاع البارد التالي؛ وبعد التسجيل لا يُعاد في العملية
/// نفسها. الطلبات المتزامنة تشترك عمليةً واحدة، وأخطاء [register] تصل إلى
/// المستدعي (هو من يسجّلها) ولا تُعلّق البوابة.
class BackgroundRegistrationGate {
  BackgroundRegistrationGate({required this.register});

  /// ينفّذ التسجيل ويعيد true إن تمّ.
  final Future<bool> Function() register;

  Future<void>? _inFlight;
  bool _registered = false;

  /// هل سُجِّلت الاستيقاظات في هذه العملية؟
  bool get isRegistered => _registered;

  /// يقيّم التسجيل إن لم يُسجَّل، ويعيد العملية الجارية إن كانت قائمة.
  Future<void> sync() {
    if (_registered) return Future<void>.value();
    final existing = _inFlight;
    if (existing != null) return existing;
    final run = register()
        .then((registered) {
          if (registered) _registered = true;
        })
        .whenComplete(() => _inFlight = null);
    _inFlight = run;
    return run;
  }
}
