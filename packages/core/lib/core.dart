/// An error returned by the API, such as `JOB_TAKEN`.
class ApiException implements Exception {
  const ApiException(this.code, {this.statusCode});

  final String code;
  final int? statusCode;

  @override
  String toString() => 'ApiException($code, $statusCode)';
}
