import 'package:dio/dio.dart';
import 'package:riverpod_clean_base/core/errors/failures.dart';

/// Converts a [DioException] into a domain [Failure].
///
/// The body of an error response is not guaranteed to be JSON: a proxy or a
/// gateway can answer with HTML, so its type is checked before reading it.
Failure mapDioException(DioException e) {
  switch (e.type) {
    case DioExceptionType.connectionError:
    case DioExceptionType.connectionTimeout:
    case DioExceptionType.sendTimeout:
    case DioExceptionType.receiveTimeout:
      return const Failure.network();
    default:
      final data = e.response?.data;
      final message = data is Map ? data['status_message'] : null;
      return Failure.server(
        message: message is String ? message : 'Server error',
        statusCode: e.response?.statusCode,
      );
  }
}
