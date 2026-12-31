import 'package:dio/dio.dart';

/// Pages made for this question: they answer 204 and nothing else. A Wi-Fi that asks for a sign-in,
/// or a line whose data ran out, answers with a page of its own instead.
const _pages = ['https://www.gstatic.com/generate_204', 'https://cp.cloudflare.com/generate_204'];

const _patience = Duration(seconds: 4);

/// Whether the internet answers, asked in two places at once: one of them may be blocked or away.
Future<bool> internetIsThere({List<String> pages = _pages, Duration patience = _patience}) async {
  final dio = Dio(BaseOptions(connectTimeout: patience, receiveTimeout: patience, followRedirects: false, validateStatus: (_) => true));
  try {
    final answers = Stream.fromFutures([for (final page in pages) _answers(dio, page, patience)]);
    return await answers.contains(true);
  } finally {
    dio.close(force: true);
  }
}

Future<bool> _answers(Dio dio, String page, Duration patience) async {
  try {
    final answer = await dio.get<Object?>(page).timeout(patience);
    return answer.statusCode == 204;
  } catch (_) {
    return false;
  }
}
