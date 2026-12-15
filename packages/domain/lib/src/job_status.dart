/// Job statuses. The server owns them; apps only display them.
enum JobStatus {
  searching('searching'),
  offered('offered'),
  onTheWay('on_the_way'),
  arrived('arrived'),
  inService('in_service'),
  inTransit('in_transit'),
  completed('completed'),
  cancelledByClient('cancelled_by_client'),
  cancelledByProvider('cancelled_by_provider'),
  noProviderFound('no_provider_found');

  const JobStatus(this.wireName);

  /// The value used by the API and the database.
  final String wireName;

  static JobStatus fromWireName(String name) => values.firstWhere(
    (status) => status.wireName == name,
    orElse: () => throw FormatException('Unknown job status', name),
  );
}
