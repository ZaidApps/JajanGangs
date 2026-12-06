import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../controllers/direct_inbox_controller.dart';
import '../services/chat_route_observer.dart';
import '../l10n/l10n.dart';
import '../widgets/character_avatar.dart';
import 'direct_chat_view.dart';

class DirectInboxView extends StatefulWidget {
  const DirectInboxView({super.key, required this.uid});
  final String uid;
  @override
  State<DirectInboxView> createState() => _DirectInboxViewState();
}

class _DirectInboxViewState extends State<DirectInboxView>
    with RouteAware, WidgetsBindingObserver {
  late final c = DirectInboxController(widget.uid);
  ModalRoute<void>? route;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    c.start();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final next = ModalRoute.of<void>(context);
    if (next != route) {
      chatRouteObserver.unsubscribe(this);
      route = next;
      if (next != null) chatRouteObserver.subscribe(this, next);
    }
  }

  @override
  void didPushNext() {
    c.stop();
  }

  @override
  void didPopNext() {
    c.start();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && (route?.isCurrent ?? false)) {
      c.start();
    } else if (state != AppLifecycleState.resumed) {
      c.stop();
    }
  }

  @override
  void dispose() {
    chatRouteObserver.unsubscribe(this);
    WidgetsBinding.instance.removeObserver(this);
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: c,
    builder: (context, _) {
      final rooms = c.rooms.values.toList()
        ..sort(
          (a, b) => (b.data()['updatedAt'] as Timestamp? ?? Timestamp(0, 0))
              .compareTo(
                a.data()['updatedAt'] as Timestamp? ?? Timestamp(0, 0),
              ),
        );
      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            context.l10n.dmInboxHint,
            style: const TextStyle(color: Color(0xFF566370)),
          ),
          const SizedBox(height: 16),
          if (c.loading) const LinearProgressIndicator(),
          if (c.failed)
            TextButton(
              onPressed: c.start,
              child: Text(context.l10n.chatLoadError),
            ),
          if (!c.loading && rooms.isEmpty)
            Padding(
              padding: const EdgeInsets.all(24),
              child: Text(context.l10n.dmNoChats, textAlign: TextAlign.center),
            ),
          for (final room in rooms) ...[
            Builder(
              builder: (context) {
                final d = room.data();
                final peer = (d['memberIds'] as List).cast<String>().firstWhere(
                  (id) => id != widget.uid,
                );
                final member = (d['members'] as Map)[peer] as Map;
                final name = member['name'] as String;
                final avatar = member['avatarId'] as String;
                final unread =
                    d['lastId'] != '' &&
                    d['lastSenderId'] != widget.uid &&
                    (d['readIds'] as Map)[widget.uid] != d['lastId'];
                return Card(
                  color: unread ? const Color(0xFFE8F6EF) : Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(24),
                    side: BorderSide(
                      color: unread
                          ? const Color(0xFF159F7B)
                          : const Color(0xFFDDE7E1),
                    ),
                  ),
                  child: ListTile(
                    contentPadding: const EdgeInsets.all(16),
                    leading: CharacterAvatar(avatarId: avatar, size: 44),
                    title: Text(
                      name,
                      style: TextStyle(
                        fontWeight: unread ? FontWeight.w900 : FontWeight.w700,
                      ),
                    ),
                    subtitle: Text(
                      d['lastText'] == ''
                          ? context.l10n.dmEmpty
                          : d['lastText'] as String,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    trailing: unread
                        ? Tooltip(
                            message: context.l10n.chatUnread,
                            child: const Icon(
                              Icons.circle,
                              color: Color(0xFF159F7B),
                              size: 12,
                            ),
                          )
                        : const Icon(Icons.chevron_right_rounded),
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => DirectChatView(
                          id: room.id,
                          uid: widget.uid,
                          peer: peer,
                          name: name,
                          avatar: avatar,
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 8),
          ],
          if (c.more)
            TextButton(
              onPressed: c.paging ? null : c.older,
              child: Text(context.l10n.chatMoreRooms),
            ),
        ],
      );
    },
  );
}
