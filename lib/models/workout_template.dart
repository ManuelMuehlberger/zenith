import 'package:uuid/uuid.dart';

import 'typedefs.dart';

class WorkoutTemplate {
  final WorkoutTemplateId id;
  String name;
  String? description;
  WorkoutFolderId? folderId;
  String? notes;
  String? lastUsed;
  int? orderIndex;
  String? coverStyle;
  String? coverColor;
  String? coverImage;

  WorkoutTemplate({
    WorkoutTemplateId? id,
    required this.name,
    this.description,
    this.folderId,
    this.notes,
    this.lastUsed,
    this.orderIndex,
    this.coverStyle,
    this.coverColor,
    this.coverImage,
  }) : id = id ?? const Uuid().v4();

  factory WorkoutTemplate.fromMap(Map<String, dynamic> map) {
    return WorkoutTemplate(
      id: map['id'] as WorkoutTemplateId,
      name: map['name'] as String,
      description: map['description'] as String?,
      folderId: map['folderId'] as WorkoutFolderId?,
      notes: map['notes'] as String?,
      lastUsed: map['lastUsed'] as String?,
      orderIndex: map['orderIndex'] as int?,
      coverStyle: map['coverStyle'] as String?,
      coverColor: map['coverColor'] as String?,
      coverImage: map['coverImage'] as String?,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'description': description,
      'folderId': folderId,
      'notes': notes,
      'lastUsed': lastUsed,
      'orderIndex': orderIndex,
      // Left out when unknown, so that writing never erases a stored cover.
      'coverStyle': ?coverStyle,
      'coverColor': ?coverColor,
      'coverImage': ?coverImage,
    };
  }

  WorkoutTemplate copyWith({
    WorkoutTemplateId? id,
    String? name,
    Object? description = _undefined,
    Object? folderId = _undefined,
    Object? notes = _undefined,
    Object? lastUsed = _undefined,
    Object? orderIndex = _undefined,
    String? coverStyle,
    String? coverColor,
    Object? coverImage = _undefined,
  }) {
    return WorkoutTemplate(
      id: id ?? this.id,
      name: name ?? this.name,
      description: description == _undefined
          ? this.description
          : description as String?,
      folderId: folderId == _undefined
          ? this.folderId
          : folderId as WorkoutFolderId?,
      notes: notes == _undefined ? this.notes : notes as String?,
      lastUsed: lastUsed == _undefined ? this.lastUsed : lastUsed as String?,
      orderIndex: orderIndex == _undefined
          ? this.orderIndex
          : orderIndex as int?,
      coverStyle: coverStyle ?? this.coverStyle,
      coverColor: coverColor ?? this.coverColor,
      coverImage: coverImage == _undefined
          ? this.coverImage
          : coverImage as String?,
    );
  }
}

// Sentinel object to distinguish between null and undefined
const Object _undefined = Object();
