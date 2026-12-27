import 'mock_http_adapter.dart';

/// What one address of the fake server answers from now on, instead of what it answered so far:
/// `adapter.instead(path).get(rows)`.
class NewAnswers {
  final MockHttpAdapter _adapter;
  final String _path;

  NewAnswers(this._adapter, this._path);

  void get(dynamic payload) => getWith((_) => _adapter.ok(payload));
  void getWith(Responder respond) => _adapter.answerFirst(MockRoute(method: 'GET', path: _path, respond: respond));
  void refuseGet(int status, String code) => getWith((_) => _adapter.error(status, code: code));

  void post(dynamic payload) => postWith((_) => _adapter.ok(payload));
  void postWith(Responder respond) => _adapter.answerFirst(MockRoute(method: 'POST', path: _path, respond: respond));

  void put(dynamic payload) => putWith((_) => _adapter.ok(payload));
  void putWith(Responder respond) => _adapter.answerFirst(MockRoute(method: 'PUT', path: _path, respond: respond));
}
