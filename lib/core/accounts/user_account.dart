import 'package:flutter/material.dart';

import '../database/app_database.dart';

/// Curated avatar icons available for user accounts/profiles.
enum AccountAvatarIcon {
  book(key: 'book', labelAr: 'مصحف', icon: Icons.menu_book_rounded),
  person(key: 'person', labelAr: 'شخصي', icon: Icons.person_rounded),
  stories(key: 'stories', labelAr: 'قراءة', icon: Icons.auto_stories_rounded),
  school(key: 'school', labelAr: 'دراسة', icon: Icons.school_rounded),
  star(key: 'star', labelAr: 'حفظ', icon: Icons.star_rounded),
  bookmark(key: 'bookmark', labelAr: 'مراجعة', icon: Icons.bookmark_rounded),
  lightbulb(key: 'lightbulb', labelAr: 'تدبر', icon: Icons.lightbulb_rounded),
  notes(key: 'notes', labelAr: 'ملاحظات', icon: Icons.edit_note_rounded);

  final String key;
  final String labelAr;
  final IconData icon;

  const AccountAvatarIcon({
    required this.key,
    required this.labelAr,
    required this.icon,
  });

  static AccountAvatarIcon fromKey(String? key) {
    return AccountAvatarIcon.values.firstWhere(
      (v) => v.key == key,
      orElse: () => AccountAvatarIcon.book,
    );
  }
}

/// Curated Chrome-style profile colors harmonized with Ihkam's palette.
abstract final class AccountAvatarColors {
  static const List<int> values = [
    0xFF5D6D36, // Olive green (accentGreen)
    0xFF2E6F95, // Deep blue
    0xFF8B4513, // Warm brown
    0xFF00796B, // Teal
    0xFF7B4B94, // Plum
    0xFFC05621, // Terracotta
    0xFFB83280, // Berry
    0xFF4A5568, // Slate
  ];

  static String labelFor(int colorValue) => switch (colorValue) {
        0xFF5D6D36 => 'أخضر زيتوني',
        0xFF2E6F95 => 'أزرق',
        0xFF8B4513 => 'بني',
        0xFF00796B => 'أزرق مخضر',
        0xFF7B4B94 => 'بنفسجي',
        0xFFC05621 => 'برتقالي داكن',
        0xFFB83280 => 'وردي داكن',
        0xFF4A5568 => 'رمادي',
        _ => 'لون الحساب',
      };
}

/// A local, passwordless profile ("حساب") with isolated Mushaf data,
/// observations, bookmarks, sessions, tadabbur notes, and reading state.
@immutable
class UserAccount {
  static const String defaultId = 'default';
  static const String defaultName = 'الحساب الرئيسي';

  final String id;
  final String name;
  final int colorValue;
  final String iconKey;
  final DateTime createdAt;

  const UserAccount({
    required this.id,
    required this.name,
    required this.colorValue,
    required this.iconKey,
    required this.createdAt,
  });

  factory UserAccount.defaultAccount() => UserAccount(
        id: defaultId,
        name: defaultName,
        colorValue: AccountAvatarColors.values.first,
        iconKey: AccountAvatarIcon.book.key,
        createdAt: DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
      );

  bool get isDefault => id == defaultId;

  String get dbFileName =>
      isDefault ? AppDatabase.dbName : 'ihkam_profile_$id.db';

  Color get color => Color(colorValue);

  AccountAvatarIcon get avatarIcon => AccountAvatarIcon.fromKey(iconKey);

  UserAccount copyWith({
    String? name,
    int? colorValue,
    String? iconKey,
  }) {
    return UserAccount(
      id: id,
      name: name ?? this.name,
      colorValue: colorValue ?? this.colorValue,
      iconKey: iconKey ?? this.iconKey,
      createdAt: createdAt,
    );
  }

  Map<String, Object?> toJson() => {
        'id': id,
        'name': name,
        'colorValue': colorValue,
        'iconKey': iconKey,
        'createdAt': createdAt.toIso8601String(),
      };

  static final RegExp _safeIdPattern = RegExp(r'^[a-zA-Z0-9_-]+$');

  static bool isValidId(String id) =>
      id.isNotEmpty && _safeIdPattern.hasMatch(id);

  static UserAccount? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final id = raw['id'];
    final name = raw['name'];
    if (id is! String || !isValidId(id) || name is! String || name.isEmpty) {
      return null;
    }
    final colorValue = raw['colorValue'];
    final iconKey = raw['iconKey'];
    final createdAtRaw = raw['createdAt'];
    return UserAccount(
      id: id,
      name: name,
      colorValue: colorValue is int
          ? colorValue
          : AccountAvatarColors.values.first,
      iconKey: iconKey is String ? iconKey : AccountAvatarIcon.book.key,
      createdAt: createdAtRaw is String
          ? (DateTime.tryParse(createdAtRaw) ??
              DateTime.fromMillisecondsSinceEpoch(0, isUtc: true))
          : DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is UserAccount &&
            other.id == id &&
            other.name == name &&
            other.colorValue == colorValue &&
            other.iconKey == iconKey);
  }

  @override
  int get hashCode => Object.hash(id, name, colorValue, iconKey);
}
