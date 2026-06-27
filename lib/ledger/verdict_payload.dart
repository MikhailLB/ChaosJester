/// Decision returned by the verdict endpoint.
///
/// `granted == true` together with a non-null [target] means the portal
/// (WebView) experience should open. Otherwise the native game is shown.
class VerdictPayload {
  const VerdictPayload({
    required this.granted,
    this.target,
    this.note,
    this.validUntil,
  });

  final bool granted;
  final String? target;
  final String? note;
  final int? validUntil;

  bool get hasTarget => target != null && target!.isNotEmpty;

  factory VerdictPayload.fromMap(Map<String, dynamic> map) {
    return VerdictPayload(
      granted: map['ok'] == true,
      target: map['url'] as String?,
      note: map['message'] as String?,
      validUntil: map['expires'] is int
          ? map['expires'] as int
          : int.tryParse('${map['expires']}'),
    );
  }

  factory VerdictPayload.failure(String reason) =>
      VerdictPayload(granted: false, note: reason);
}
