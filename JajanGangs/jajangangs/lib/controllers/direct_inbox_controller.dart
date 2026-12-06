import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../services/direct_chat_service.dart';

class DirectInboxController extends ChangeNotifier {
  DirectInboxController(this.uid);
  final String uid;
  final service = DirectChatService();
  final rooms = <String, QueryDocumentSnapshot<Map<String, dynamic>>>{};
  StreamSubscription? subscription;
  DocumentSnapshot<Map<String, dynamic>>? cursor;
  bool loading = true,
      failed = false,
      more = false,
      paging = false,
      disposed = false;
  int generation = 0;
  void emit() {
    if (!disposed) notifyListeners();
  }

  void stop() {
    generation++;
    subscription?.cancel();
    subscription = null;
  }

  void start() {
    stop();
    final token = generation;
    loading = true;
    failed = false;
    cursor = null;
    rooms.clear();
    subscription = service
        .inbox(uid)
        .limit(20)
        .snapshots()
        .listen(
          (page) {
            if (disposed || token != generation) return;
            for (final doc in page.docs) {
              rooms[doc.id] = doc;
            }
            if (cursor == null && !page.metadata.isFromCache) {
              cursor = page.docs.lastOrNull;
              more = page.docs.length == 20;
            }
            loading = false;
            failed = false;
            emit();
          },
          onError: (Object _) {
            if (disposed || token != generation) return;
            loading = false;
            failed = true;
            emit();
          },
        );
    emit();
  }

  Future<void> older() async {
    if (paging || !more || cursor == null) return;
    final token = generation;
    paging = true;
    emit();
    try {
      final page = await service
          .inbox(uid)
          .startAfterDocument(cursor!)
          .limit(20)
          .get()
          .timeout(const Duration(seconds: 15));
      if (disposed || token != generation) return;
      for (final doc in page.docs) {
        rooms[doc.id] = doc;
      }
      if (page.docs.isNotEmpty) cursor = page.docs.last;
      more = page.docs.length == 20;
    } catch (_) {
      if (token == generation) failed = true;
    } finally {
      paging = false;
      emit();
    }
  }

  @override
  void dispose() {
    disposed = true;
    stop();
    super.dispose();
  }
}
