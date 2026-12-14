import 'dart:js_interop';

@JS('enableMolPush')
external JSPromise<JSString> _enable(JSString token);

@JS('testMolPush')
external JSPromise<JSString> _test(JSString token);

Future<String> enablePush(String token) async => (await _enable(token.toJS).toDart).toDart;
Future<String> testPush(String token) async => (await _test(token.toJS).toDart).toDart;
