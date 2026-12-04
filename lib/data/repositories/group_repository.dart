import 'dart:async';

import 'package:uuid/uuid.dart';

import '../models/group.dart';
import '../models/payment_record.dart';

class GroupException implements Exception {
  final String message;

  const GroupException(this.message);

  @override
  String toString() => message;
}

abstract class GroupRepository {
  Stream<List<Group>> watchGroups();

  Future<Group?> getById(String id);

  Future<Group> create(String name, List<String> memberEmails);

  Stream<List<PaymentRecord>> watchPayments(String groupId, String period);

  Future<String?> findUserIdByEmail(String email);

  Future<Map<String, String>> getMemberNames(List<String> memberIds);
}

/// Kisi 1'in Drift tablolari hazir olana kadar bellekte calisan sahte veri.
class FakeGroupRepository implements GroupRepository {
  static const seedPeriod = '2026-11';

  final String currentUserId;
  final String currentUserName;

  final _uuid = const Uuid();
  final _changes = StreamController<void>.broadcast();

  final Map<String, String> _uidByEmail = {
    'ayse@mail.com': 'u-ayse',
    'mert@mail.com': 'u-mert',
    'can@mail.com': 'u-can',
  };
  final Map<String, String> _nameByUid = {
    'u-ayse': 'Ayse',
    'u-mert': 'Mert',
    'u-can': 'Can',
  };

  final List<Group> _groups = [];
  final List<PaymentRecord> _payments = [];

  FakeGroupRepository({
    required this.currentUserId,
    this.currentUserName = 'You',
  }) {
    _seed();
  }

  @override
  Stream<List<Group>> watchGroups() async* {
    yield _visibleGroups();
    await for (final _ in _changes.stream) {
      yield _visibleGroups();
    }
  }

  @override
  Future<Group?> getById(String id) async {
    return _visibleGroups().where((g) => g.id == id).firstOrNull;
  }

  @override
  Future<Group> create(String name, List<String> memberEmails) async {
    final trimmedName = name.trim();
    if (trimmedName.isEmpty) {
      throw const GroupException('Group name is required.');
    }

    final memberIds = <String>{currentUserId};
    for (final email in memberEmails) {
      final uid = await findUserIdByEmail(email);
      if (uid == null) {
        throw GroupException('User not found: ${email.trim()}');
      }
      memberIds.add(uid);
    }

    final group = Group(
      id: _uuid.v4(),
      name: trimmedName,
      ownerId: currentUserId,
      memberIds: memberIds.toList(),
      updatedAt: DateTime.now(),
    );
    _groups.add(group);
    _changes.add(null);
    return group;
  }

  @override
  Stream<List<PaymentRecord>> watchPayments(
    String groupId,
    String period,
  ) async* {
    yield _paymentsOf(groupId, period);
    await for (final _ in _changes.stream) {
      yield _paymentsOf(groupId, period);
    }
  }

  @override
  Future<String?> findUserIdByEmail(String email) async {
    return _uidByEmail[email.trim().toLowerCase()];
  }

  @override
  Future<Map<String, String>> getMemberNames(List<String> memberIds) async {
    return {
      for (final id in memberIds)
        id: id == currentUserId ? currentUserName : (_nameByUid[id] ?? id),
    };
  }

  List<Group> _visibleGroups() {
    return List.unmodifiable(
      _groups.where(
        (g) => !g.isDeleted && g.memberIds.contains(currentUserId),
      ),
    );
  }

  List<PaymentRecord> _paymentsOf(String groupId, String period) {
    return List.unmodifiable(
      _payments.where(
        (p) => p.groupId == groupId && p.period == period && !p.isDeleted,
      ),
    );
  }

  void _seed() {
    final now = DateTime.now();

    Group group(String id, String name, List<String> others) {
      return Group(
        id: id,
        name: name,
        ownerId: currentUserId,
        memberIds: [currentUserId, ...others],
        updatedAt: now,
      );
    }

    void payments(String groupId, double share, Map<String, PayStatus> byMember) {
      byMember.forEach((memberId, status) {
        _payments.add(
          PaymentRecord(
            id: '$groupId-$memberId-$seedPeriod',
            subscriptionId: 'sub-$groupId',
            groupId: groupId,
            memberId: memberId,
            period: seedPeriod,
            shareAmount: share,
            status: status,
            paidAt: status == PayStatus.paid ? now : null,
            updatedAt: now,
          ),
        );
      });
    }

    _groups.addAll([
      group('g-flatmates', 'Flat mates', ['u-ayse', 'u-mert', 'u-can']),
      group('g-family', 'Family', ['u-ayse']),
      group('g-study', 'Study Group', ['u-mert', 'u-can']),
    ]);

    payments('g-flatmates', 49.99, {
      'u-ayse': PayStatus.paid,
      'u-mert': PayStatus.pending,
      'u-can': PayStatus.pending,
      currentUserId: PayStatus.paid,
    });
    payments('g-family', 47.50, {
      'u-ayse': PayStatus.paid,
      currentUserId: PayStatus.pending,
    });
    payments('g-study', 50.00, {
      'u-mert': PayStatus.pending,
      'u-can': PayStatus.pending,
      currentUserId: PayStatus.paid,
    });
  }
}
