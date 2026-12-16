import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/app_user.dart';
import '../models/group.dart';
import '../models/payment_record.dart';
import '../models/subscription.dart';

abstract class RemoteSyncGateway {
  Stream<List<AppUser>> watchUsers();
  Stream<List<Group>> watchUserGroups(String userId);
  Stream<List<PaymentRecord>> watchGroupPayments(String groupId);

  /// Kullanıcının kendi oluşturduğu abonelikler.
  Stream<List<Subscription>> watchOwnedSubscriptions(String userId);

  /// Bir gruba bağlı paylaşımlı abonelikler (grup üyeleri okuyabilir).
  Stream<List<Subscription>> watchGroupSubscriptions(String groupId);

  Future<void> pushGroup(Group group);
  Future<void> pushPaymentRecord(PaymentRecord payment);
  Future<void> pushSubscription(Subscription subscription);

  Future<String?> findUserIdByEmail(String email);
  Future<Map<String, String>> getUserNames(List<String> userIds);
}

class FirestoreSyncGateway implements RemoteSyncGateway {
  final FirebaseFirestore _firestore;

  FirestoreSyncGateway({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  @override
  Stream<List<AppUser>> watchUsers() {
    return _firestore.collection('users').snapshots().map(
          (snap) => snap.docs
              .map((doc) => AppUser.fromMap(doc.data(), uid: doc.id))
              .toList(),
        );
  }

  @override
  Stream<List<Group>> watchUserGroups(String userId) {
    return _firestore
        .collection('groups')
        .where('memberIds', arrayContains: userId)
        .snapshots()
        .map(
          (snap) => snap.docs
              .map((doc) => Group.fromMap({...doc.data(), 'id': doc.id}))
              .toList(),
        );
  }

  @override
  Stream<List<PaymentRecord>> watchGroupPayments(String groupId) {
    return _firestore
        .collection('paymentRecords')
        .where('groupId', isEqualTo: groupId)
        .snapshots()
        .map(
          (snap) => snap.docs
              .map((doc) => PaymentRecord.fromMap({...doc.data(), 'id': doc.id}))
              .toList(),
        );
  }

  @override
  Stream<List<Subscription>> watchOwnedSubscriptions(String userId) {
    return _firestore
        .collection('subscriptions')
        .where('ownerId', isEqualTo: userId)
        .snapshots()
        .map(
          (snap) => snap.docs
              .map(
                (doc) => Subscription.fromMap({...doc.data(), 'id': doc.id}),
              )
              .toList(),
        );
  }

  // firestore.rules paylaşımlı aboneliği yalnızca type == 'shared' ve grup üyesi
  // için okumaya izin verir; sorgu bu iki koşulu da sabitlemeli.
  @override
  Stream<List<Subscription>> watchGroupSubscriptions(String groupId) {
    return _firestore
        .collection('subscriptions')
        .where('groupId', isEqualTo: groupId)
        .where('type', isEqualTo: SubType.shared.name)
        .snapshots()
        .map(
          (snap) => snap.docs
              .map(
                (doc) => Subscription.fromMap({...doc.data(), 'id': doc.id}),
              )
              .toList(),
        );
  }

  @override
  Future<void> pushGroup(Group group) {
    return _firestore
        .collection('groups')
        .doc(group.id)
        .set(group.toMap(), SetOptions(merge: true));
  }

  @override
  Future<void> pushPaymentRecord(PaymentRecord payment) {
    return _firestore
        .collection('paymentRecords')
        .doc(payment.id)
        .set(payment.toMap(), SetOptions(merge: true));
  }

  @override
  Future<void> pushSubscription(Subscription subscription) {
    return _firestore
        .collection('subscriptions')
        .doc(subscription.id)
        .set(subscription.toMap(), SetOptions(merge: true));
  }

  @override
  Future<String?> findUserIdByEmail(String email) async {
    final normalized = email.trim().toLowerCase();
    final snap = await _firestore
        .collection('users')
        .where('email', isEqualTo: normalized)
        .limit(1)
        .get();
    if (snap.docs.isEmpty) return null;
    return snap.docs.first.id;
  }

  @override
  Future<Map<String, String>> getUserNames(List<String> userIds) async {
    final result = <String, String>{};
    for (final uid in userIds.toSet()) {
      final doc = await _firestore.collection('users').doc(uid).get();
      final data = doc.data();
      if (data == null) continue;
      final name = (data['displayName'] as String?)?.trim() ?? '';
      final email = (data['email'] as String?)?.trim() ?? '';
      result[uid] = name.isNotEmpty ? name : email;
    }
    return result;
  }
}
