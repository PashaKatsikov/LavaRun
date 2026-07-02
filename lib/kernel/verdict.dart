/// Parsed reply from the verdict endpoint.
///
/// A positive verdict carries a [target] URL (portal experience) and an
/// optional [validUntil] unix timestamp. A negative verdict (or a
/// transport failure) carries a [note] describing why.
class Verdict {
  const Verdict({
    required this.granted,
    this.target,
    this.note,
    this.validUntil,
  });

  final bool granted;
  final String? target;
  final String? note;
  final int? validUntil;

  bool get hasTarget => granted && target != null && target!.isNotEmpty;

  factory Verdict.fromMap(Map<String, dynamic> map) {
    return Verdict(
      granted: map['ok'] as bool? ?? false,
      target: map['url'] as String?,
      note: map['message'] as String?,
      validUntil: map['expires'] as int?,
    );
  }

  factory Verdict.failure(String note) => Verdict(granted: false, note: note);
}
