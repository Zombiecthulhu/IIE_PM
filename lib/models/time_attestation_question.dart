import 'baserow_parsing.dart';

enum AttestationAppliesTo { signIn, signOut, both }

AttestationAppliesTo attestationAppliesToFromString(String raw) {
  final t = raw.trim().toLowerCase();
  if (t == 'sign out') return AttestationAppliesTo.signOut;
  if (t == 'both') return AttestationAppliesTo.both;
  return AttestationAppliesTo.signIn;
}

String attestationAppliesToLabel(AttestationAppliesTo v) {
  switch (v) {
    case AttestationAppliesTo.signIn:
      return 'Sign In';
    case AttestationAppliesTo.signOut:
      return 'Sign Out';
    case AttestationAppliesTo.both:
      return 'Both';
  }
}

/// Row in Time Attestation Questions (791).
class TimeAttestationQuestion {
  const TimeAttestationQuestion({
    required this.id,
    required this.question,
    required this.appliesTo,
    required this.required,
    required this.active,
    required this.sortOrder,
  });

  final int id;
  final String question;
  final AttestationAppliesTo appliesTo;
  final bool required;
  final bool active;
  final num sortOrder;

  bool appliesForSignIn() =>
      appliesTo == AttestationAppliesTo.signIn ||
      appliesTo == AttestationAppliesTo.both;

  bool appliesForSignOut() =>
      appliesTo == AttestationAppliesTo.signOut ||
      appliesTo == AttestationAppliesTo.both;

  factory TimeAttestationQuestion.fromJson(Map<String, dynamic> json) {
    return TimeAttestationQuestion(
      id: asInt(json['id']),
      question: asString(json['Question']),
      appliesTo: attestationAppliesToFromString(asString(json['Applies To'])),
      required: asBool(json['Required']),
      active: json['Active'] == null ? true : asBool(json['Active']),
      sortOrder: asNum(json['Sort Order']),
    );
  }
}
