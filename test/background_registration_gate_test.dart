import 'package:aqim/presentation/prayers/domain/background_registration_gate.dart';
import 'package:flutter_test/flutter_test.dart';

/// بوابة تسجيل استيقاظات الخلفية: تُقيَّم عند كل تفعيل (الموقع أو إشعارات
/// الصلاة)، ولا تتذكّر إلا تسجيلًا ناجحًا — وإلا بقي من فعّلها في الجلسة بلا
/// استيقاظات حتى الإقلاع البارد التالي.
void main() {
  test('تقييم انتهى بلا تسجيل يُعاد عند التفعيل التالي', () async {
    var attempts = 0;
    var eligible = false;
    final gate = BackgroundRegistrationGate(
      register: () async {
        attempts++;
        return eligible;
      },
    );

    await gate.sync();
    expect(attempts, 1);

    eligible = true;
    await gate.sync();
    expect(attempts, 2);

    // سُجِّل مرة: لا تكرار.
    await gate.sync();
    expect(attempts, 2);
    expect(gate.isRegistered, isTrue);
  });

  test('الطلبان المتزامنان يشتركان عملية واحدة', () async {
    final gate = BackgroundRegistrationGate(register: () async => false);

    final first = gate.sync();
    final second = gate.sync();

    expect(identical(first, second), isTrue);
    await first;
  });

  test('خطأ التسجيل يصل إلى المستدعي ولا يعلّق البوابة', () async {
    var attempts = 0;
    final gate = BackgroundRegistrationGate(
      register: () async {
        attempts++;
        if (attempts == 1) throw StateError('plugin unavailable');
        return true;
      },
    );

    await expectLater(gate.sync(), throwsStateError);
    expect(gate.isRegistered, isFalse);

    await gate.sync();
    expect(attempts, 2);
    expect(gate.isRegistered, isTrue);
  });
}
