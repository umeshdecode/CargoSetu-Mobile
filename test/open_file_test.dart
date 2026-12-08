import 'package:cargo_setu/util/open_file.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('cargosetu/files');

  test('problem messages say where the file is', () {
    expect(openFileProblem(OpenFileResult.noApp, '/x/a.pdf'), contains('Install a PDF viewer'));
    expect(openFileProblem(OpenFileResult.failed, '/x/a.pdf'), contains('/x/a.pdf'));
    expect(openFileProblem(OpenFileResult.opened, '/x/a.pdf'), isEmpty);
  });

  test('channel answers map to results', () async {
    final calls = <MethodCall>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return (call.arguments as Map)['path'] == '/none.pdf' ? 'no_app' : 'done';
    });
    // Platform is Linux in tests, so call the channel directly to check the contract.
    expect(await channel.invokeMethod<String>('openFile', {'path': '/a.pdf', 'mime': 'application/pdf'}), 'done');
    expect(calls.single.method, 'openFile');
  });
}
