import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/auth_session.dart';
import 'friends_service.dart';
import 'social_safety_service.dart';

class DirectChatService {
  final db = FirebaseFirestore.instance;
  DocumentReference<Map<String, dynamic>> room(String id) =>
      db.collection('direct_chats').doc(id);
  DocumentReference<Map<String, dynamic>> settings(String uid) => db
      .collection('users')
      .doc(uid)
      .collection('chat_settings')
      .doc('privacy');
  DocumentReference<Map<String, dynamic>> link(String uid, String peer) =>
      db.collection('users').doc(uid).collection('direct_links').doc(peer);
  Query<Map<String, dynamic>> messages(String id) =>
      room(id).collection('messages').orderBy('createdAt', descending: true);
  Query<Map<String, dynamic>> inbox(String uid) => db
      .collection('direct_chats')
      .where('memberIds', arrayContains: uid)
      .orderBy('updatedAt', descending: true);

  Future<String> open(
    String uid,
    String peer,
    String name,
    String avatar,
  ) async {
    FriendsService().requireUser(uid);
    if (uid == peer) throw const AuthFailure('dmUnavailable');
    final candidate = db.collection('direct_chats').doc();
    return db
        .runTransaction((tx) async {
          final existing = await tx.get(link(uid, peer));
          if (existing.exists) return existing.data()!['roomId'] as String;
          final reverse = await tx.get(link(peer, uid));
          if (reverse.exists) return reverse.data()!['roomId'] as String;
          await SocialSafetyService().requireUnblocked(tx, uid, peer);
          final privacy = await tx.get(settings(peer));
          final friend = await tx.get(FriendsService().relation(uid, peer));
          if (privacy.data()?['audience'] == 'friends' &&
              friend.data()?['status'] != 'ACCEPTED') {
            throw const AuthFailure('dmRestricted');
          }
          final profile = (await tx.get(db.collection('users').doc(uid)))
              .data();
          if (profile == null) throw const AuthFailure('profileMissing');
          tx.set(candidate, {
            'memberIds': [uid, peer],
            'members': {
              uid: {'name': profile['name'], 'avatarId': profile['avatarId']},
              peer: {'name': name, 'avatarId': avatar},
            },
            'createdAt': FieldValue.serverTimestamp(),
            'updatedAt': FieldValue.serverTimestamp(),
            'lastId': '',
            'lastText': '',
            'lastSenderId': '',
            'readIds': <String, String>{},
          });
          tx.set(link(uid, peer), {'roomId': candidate.id});
          tx.set(link(peer, uid), {'roomId': candidate.id});
          return candidate.id;
        })
        .timeout(const Duration(seconds: 20));
  }

  Future<void> send(
    String id,
    String uid,
    String messageId,
    String text,
  ) async {
    FriendsService().requireUser(uid);
    if (text.trim().isEmpty || text.runes.length > 1000)
      throw const AuthFailure('dmSendFailed');
    final ref = room(id);
    final msg = ref.collection('messages').doc(messageId);
    await db
        .runTransaction((tx) async {
          final prior = await tx.get(msg);
          if (prior.exists) return;
          final data = (await tx.get(ref)).data();
          final profile = (await tx.get(db.collection('users').doc(uid)))
              .data();
          if (data == null ||
              profile == null ||
              !(data['memberIds'] as List).contains(uid))
            throw const AuthFailure('dmUnavailable');
          final portrait = {
            'name': profile['name'],
            'avatarId': profile['avatarId'],
          };
          tx.set(msg, {
            ...portrait,
            'senderId': uid,
            'text': text,
            'createdAt': FieldValue.serverTimestamp(),
          });
          tx.update(ref, {
            'members': {
              ...Map<String, dynamic>.from(data['members'] as Map),
              uid: portrait,
            },
            'lastId': messageId,
            'lastText': text,
            'lastSenderId': uid,
            'updatedAt': FieldValue.serverTimestamp(),
          });
        })
        .timeout(const Duration(seconds: 25));
  }

  Future<void> markRead(String id, String uid, String lastId) =>
      room(id)
          .update({'readIds.$uid': lastId})
          .timeout(const Duration(seconds: 15));
  Future<void> setPrivacy(String uid, bool friendsOnly) async {
    FriendsService().requireUser(uid);
    await settings(uid)
        .set({'audience': friendsOnly ? 'friends' : 'everyone'})
        .timeout(const Duration(seconds: 15));
  }
}
