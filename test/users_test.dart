import 'package:flutter_test/flutter_test.dart';
import 'package:vgai_mobile/features/users/users_screen.dart';
import 'package:vgai_mobile/models/models.dart';

UserProfile u(String name, {String role = 'viewer', bool active = true}) => UserProfile(
      id: name,
      email: '${name.toLowerCase()}@example.com',
      name: name,
      role: role,
      status: active ? 'active' : 'inactive',
    );

void main() {
  final users = [
    u('Zara', role: 'admin'),
    u('bilal', role: 'officer'),
    u('Omar', active: false),
    u('Ali', active: false),
  ];

  test('pending users come first, then by name, case-insensitive', () {
    final names = filterUsers(users, UserFilter.all, '').map((e) => e.name);
    expect(names, ['Ali', 'Omar', 'bilal', 'Zara']);
  });

  test('filters by status', () {
    expect(filterUsers(users, UserFilter.pending, '').map((e) => e.name), ['Ali', 'Omar']);
    expect(filterUsers(users, UserFilter.active, '').map((e) => e.name), ['bilal', 'Zara']);
  });

  test('searches name and email', () {
    expect(filterUsers(users, UserFilter.all, 'ZAR').single.name, 'Zara');
    expect(filterUsers(users, UserFilter.all, 'omar@').single.name, 'Omar');
    expect(filterUsers(users, UserFilter.active, 'omar'), isEmpty);
  });

  test('only admins are admins', () {
    expect(u('a', role: 'admin').isAdmin, isTrue);
    expect(u('m', role: 'manager').isAdmin, isFalse);
  });

  test('every role has a description', () {
    expect(userRoles.keys, ['admin', 'manager', 'officer', 'viewer']);
  });
}
