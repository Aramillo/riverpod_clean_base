import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:riverpod_clean_base/core/errors/failures.dart';
import 'package:riverpod_clean_base/core/network/dio_error_mapper.dart';

DioException _badResponse(int statusCode, Object? body) {
  final request = RequestOptions();
  return DioException.badResponse(
    statusCode: statusCode,
    requestOptions: request,
    response: Response(
      requestOptions: request,
      statusCode: statusCode,
      data: body,
    ),
  );
}

void main() {
  test('uses the TMDB message when the body is JSON', () {
    expect(
      mapDioException(_badResponse(401, {'status_message': 'Invalid token'})),
      const Failure.server(message: 'Invalid token', statusCode: 401),
    );
  });

  test('does not throw when the body is not JSON', () {
    expect(
      mapDioException(_badResponse(502, '<html>Bad gateway</html>')),
      const Failure.server(message: 'Server error', statusCode: 502),
    );
  });

  for (final type in [
    DioExceptionType.connectionError,
    DioExceptionType.connectionTimeout,
    DioExceptionType.sendTimeout,
    DioExceptionType.receiveTimeout,
  ]) {
    test('maps ${type.name} to a network failure', () {
      expect(
        mapDioException(
          DioException(requestOptions: RequestOptions(), type: type),
        ),
        const Failure.network(),
      );
    });
  }
}
