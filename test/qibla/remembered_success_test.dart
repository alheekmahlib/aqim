import 'package:aqim/presentation/qibla/domain/remembered_success.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('asks the probe and answers yes on success', () async {
    final remembered = RememberedSuccess();

    final answer = await remembered.run(() async => true);

    expect(answer, isTrue);
    expect(remembered.isKnown, isTrue);
  });

  test('skips the probe once it has answered yes', () async {
    var probes = 0;
    final remembered = RememberedSuccess();
    await remembered.run(() async {
      probes++;
      return true;
    });

    final answer = await remembered.run(() async {
      probes++;
      return true;
    });

    expect(answer, isTrue);
    expect(probes, 1);
  });

  test('asks again after a failure, in case it was transient', () async {
    final answers = [false, true, true];
    final remembered = RememberedSuccess();

    final results = [
      for (var i = 0; i < answers.length; i++)
        await remembered.run(() async => answers[i]),
    ];

    expect(results, [false, true, true]);
    expect(remembered.isKnown, isTrue);
  });
}
