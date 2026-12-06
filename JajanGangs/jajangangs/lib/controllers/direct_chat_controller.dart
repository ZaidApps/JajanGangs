import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../services/direct_chat_service.dart';
import '../services/friends_service.dart';
import '../services/social_safety_service.dart';

class DirectChatController extends ChangeNotifier {
  DirectChatController(this.id, this.uid, this.peer);
  final String id, uid, peer;
  final service = DirectChatService();
  final messages = <String, Map<String, dynamic>>{};
  final pending = <String, Map<String, dynamic>>{};
  Map<String, dynamic>? data;
  final subs = <StreamSubscription>[];
  final policies = <String, DocumentSnapshot<Map<String, dynamic>>>{};
  DocumentSnapshot<Map<String, dynamic>>? cursor;
  bool loading = true,
      failed = false,
      more = true,
      paging = false,
      disposed = false,
      active = false;
  int generation = 0;
  String? reading;
  bool get allowed =>
      data != null && (data!['memberIds'] as List).contains(uid);
  bool get canSend =>
      active &&
      allowed &&
      policies.length == 4 &&
      !policies['ownBlock']!.exists &&
      !policies['peerBlock']!.exists &&
      (policies['friend']!.data()?['status'] == 'ACCEPTED' ||
          (policies['peer']!.data()?['audience'] ?? 'everyone') == 'everyone');
  void emit() {
    if (!disposed) notifyListeners();
  }

  void stop() {
    active = false;
    generation++;
    for (final s in subs) {
      unawaited(s.cancel());
    }
    subs.clear();
    policies.clear();
  }

  void start() {
    stop();
    active = true;
    final token = generation;
    loading = true;
    failed = false;
    messages.clear();
    cursor = null;
    more = true;
    final safety = SocialSafetyService();
    final refs = {
      'peer': service.settings(peer),
      'friend': FriendsService().relation(uid, peer),
      'ownBlock': safety.blockRef(uid, peer),
      'peerBlock': safety.blockRef(peer, uid),
    };
    for (final entry in refs.entries) {
      subs.add(
        entry.value.snapshots().listen(
          (doc) {
            if (disposed || token != generation) return;
            policies[entry.key] = doc;
            emit();
          },
          onError: (Object _) {
            if (disposed || token != generation) return;
            policies.remove(entry.key);
            failed = true;
            emit();
          },
        ),
      );
    }
    subs.add(
      service
          .room(id)
          .snapshots()
          .listen(
            (doc) {
              if (disposed || token != generation) return;
              data = doc.data();
              loading = false;
              emit();
              unawaited(markRead());
            },
            onError: (Object _) {
              if (disposed || token != generation) return;
              data = null;
              loading = false;
              failed = true;
              emit();
            },
          ),
    );
    subs.add(
      service
          .messages(id)
          .limit(30)
          .snapshots(includeMetadataChanges: true)
          .listen(
            (page) {
              if (disposed || token != generation) return;
              for (final doc in page.docs) {
                messages[doc.id] = {
                  ...doc.data(),
                  'sending': doc.metadata.hasPendingWrites,
                };
                if (!doc.metadata.hasPendingWrites) pending.remove(doc.id);
              }
              if (cursor == null && !page.metadata.isFromCache) {
                cursor = page.docs.lastOrNull;
                more = page.docs.length == 30;
              }
              loading = false;
              emit();
            },
            onError: (Object _) {
              if (disposed || token != generation) return;
              loading = false;
              failed = true;
              emit();
            },
          ),
    );
    emit();
  }

  Future<void> older() async {
    if (!active || paging || !more || cursor == null) return;
    final token = generation;
    paging = true;
    emit();
    try {
      final page = await service
          .messages(id)
          .startAfterDocument(cursor!)
          .limit(30)
          .get()
          .timeout(const Duration(seconds: 15));
      if (disposed || token != generation) return;
      for (final doc in page.docs) {
        messages[doc.id] = doc.data();
      }
      if (page.docs.isNotEmpty) cursor = page.docs.last;
      more = page.docs.length == 30;
    } catch (_) {
      if (token == generation) failed = true;
    } finally {
      paging = false;
      emit();
    }
  }

  Future<void> send(String text, {String? retryId}) async {
    if (!canSend || text.trim().isEmpty) return;
    final messageId =
        retryId ?? service.room(id).collection('messages').doc().id;
    if (pending[messageId]?['sending'] == true) return;
    final portrait = (data?['members'] as Map?)?[uid] as Map? ?? {};
    pending[messageId] = {
      'senderId': uid,
      'name': portrait['name'],
      'avatarId': portrait['avatarId'],
      'text': text.trim(),
      'createdAt': Timestamp.now(),
      'sending': true,
    };
    emit();
    try {
      await service.send(id, uid, messageId, text.trim());
      if (disposed) return;
      final saved = pending.remove(messageId);
      if (saved != null) messages[messageId] = {...saved, 'sending': false};
    } catch (_) {
      if (disposed) return;
      if (pending.containsKey(messageId))
        pending[messageId] = {
          ...pending[messageId]!,
          'sending': false,
          'error': 'dmSendFailed',
        };
    }
    emit();
  }

  Future<void> markRead() async {
    final last = data?['lastId'] as String? ?? '';
    if (!active ||
        !allowed ||
        data?['lastSenderId'] == uid ||
        last.isEmpty ||
        reading != null ||
        (data?['readIds'] as Map?)?[uid] == last)
      return;
    reading = last;
    try {
      await service.markRead(id, uid, last);
    } catch (_) {
    } finally {
      reading = null;
      if (active && data?['lastId'] != last) unawaited(markRead());
    }
  }

  @override
  void dispose() {
    disposed = true;
    stop();
    super.dispose();
  }
}
