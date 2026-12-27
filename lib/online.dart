import 'dart:convert';
import 'dart:io';

typedef Fetch = Future<String> Function(Uri url);

const _patience = Duration(seconds: 20);

/// The body of a page, or an [IOException] when it cannot be had.
Future<String> download(Uri url) async {
  final client = HttpClient()..connectionTimeout = _patience;
  try {
    final response = await (await client.getUrl(url)).close();
    if (response.statusCode != HttpStatus.ok) {
      throw HttpException('${response.statusCode}', uri: url);
    }
    return await response
        .transform(utf8.decoder)
        .timeout(
          _patience,
          onTimeout: (sink) => sink.addError(const SocketException('Too slow')),
        )
        .join();
  } finally {
    client.close(force: true);
  }
}
