import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:zikray/online.dart';

void main() {
  late HttpServer server;
  late Uri url;
  setUp(() async {
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    url = Uri.parse('http://${server.address.host}:${server.port}/');
  });
  tearDown(() => server.close(force: true));

  void answer(int status, String body) => server.listen(
    (request) => request.response
      ..statusCode = status
      ..headers.contentType = ContentType('text', 'plain', charset: 'utf-8')
      ..write(body)
      ..close(),
  );

  test('the page comes as it was sent', () async {
    // Arrange
    answer(200, 'قُلْ هُوَ');

    // Act
    final page = await download(url);

    // Assert
    expect(page, 'قُلْ هُوَ');
  });

  test('an error page is an error', () async {
    // Arrange
    answer(503, 'busy');

    // Act
    final page = download(url);

    // Assert
    await expectLater(
      page,
      throwsA(isA<HttpException>().having((e) => e.message, 'status', '503')),
    );
  });

  test('without a connection it fails as input and output do', () async {
    // Arrange
    await server.close(force: true);

    // Act
    final page = download(url);

    // Assert
    await expectLater(page, throwsA(isA<IOException>()));
  });
}
