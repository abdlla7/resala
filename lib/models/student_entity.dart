import 'package:equatable/equatable.dart';

/// Domain model for a student document stored at `/students/{id}`.
///
/// A single document can be linked to multiple Google accounts (siblings /
/// twins sharing a phone number) via the [linkedUids] array.
/// Firebase imports are deliberately absent so this model stays testable.
class StudentEntity extends Equatable {
  const StudentEntity({
    required this.id,
    required this.name,
    required this.phone,
    required this.grade,
    required this.centerName,
    this.linkedUids = const [],
  });

  /// Auto-generated Firestore document ID (empty string when not yet persisted).
  final String id;

  /// الاسم الثلاثي.
  final String name;

  /// رقم الهاتف — primary search key for sibling disambiguation.
  final String phone;

  /// Grade key, e.g. `'1st_prep'`.
  final String grade;

  /// اسم السنتر.
  final String centerName;

  /// All Google UIDs linked to this student record.
  /// New UIDs are appended via Firestore `FieldValue.arrayUnion`.
  final List<String> linkedUids;

  // ── Serialisation ─────────────────────────────────────────────────────────

  /// Converts this entity to a Firestore-compatible map.
  /// Do NOT include [id] — Firestore manages the document ID externally.
  Map<String, dynamic> toMap() => {
        'name': name,
        'phone': phone,
        'grade': grade,
        'center_name': centerName,
        'linked_uids': linkedUids,
      };

  factory StudentEntity.fromMap(Map<String, dynamic> data, String id) {
    return StudentEntity(
      id: id,
      name: data['name'] as String? ?? '',
      phone: data['phone'] as String? ?? '',
      grade: data['grade'] as String? ?? '',
      centerName: data['center_name'] as String? ?? '',
      linkedUids:
          List<String>.from(data['linked_uids'] as List? ?? const <dynamic>[]),
    );
  }

  StudentEntity copyWith({
    String? id,
    String? name,
    String? phone,
    String? grade,
    String? centerName,
    List<String>? linkedUids,
  }) {
    return StudentEntity(
      id: id ?? this.id,
      name: name ?? this.name,
      phone: phone ?? this.phone,
      grade: grade ?? this.grade,
      centerName: centerName ?? this.centerName,
      linkedUids: linkedUids ?? this.linkedUids,
    );
  }

  @override
  List<Object?> get props => [id, name, phone, grade, centerName, linkedUids];
}
