class OutboxActionResult {
  const OutboxActionResult({
    this.remoteId,
    this.remoteModified,
    this.followUpPatch,
  });

  final int? remoteId;
  final String? remoteModified;

  /// Fields Metron would not accept in this request and that still need
  /// sending to the item it created.
  final Map<String, dynamic>? followUpPatch;
}
