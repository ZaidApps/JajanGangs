import 'dart:async';

import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../controllers/direct_chat_controller.dart';
import '../l10n/l10n.dart';
import '../models/auth_session.dart';
import '../services/direct_chat_service.dart';
import '../services/chat_route_observer.dart';
import '../widgets/character_avatar.dart';
import 'friend_profile_view.dart';

class MessageProfileButton extends StatefulWidget {
  const MessageProfileButton({
    super.key,
    required this.uid,
    required this.peer,
    required this.name,
    required this.avatar,
    this.enabled = true,
  });
  final String uid, peer, name, avatar;
  final bool enabled;
  @override
  State<MessageProfileButton> createState() => _MessageProfileButtonState();
}

class _MessageProfileButtonState extends State<MessageProfileButton> {
  bool busy = false;
  Future<void> open() async {
    setState(() => busy = true);
    try {
      final id = await DirectChatService().open(
        widget.uid,
        widget.peer,
        widget.name,
        widget.avatar,
      );
      if (!mounted) return;
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => DirectChatView(
            id: id,
            uid: widget.uid,
            peer: widget.peer,
            name: widget.name,
            avatar: widget.avatar,
          ),
        ),
      );
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              e is AuthFailure
                  ? context.l10n.message(e.message)
                  : context.l10n.dmUnavailable,
            ),
          ),
        );
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => FilledButton.icon(
    style: FilledButton.styleFrom(
      backgroundColor: const Color(0xFF102C42),
      padding: const EdgeInsets.all(16),
    ),
    onPressed: busy || !widget.enabled ? null : open,
    icon: busy
        ? const SizedBox.square(
            dimension: 18,
            child: CircularProgressIndicator(strokeWidth: 2),
          )
        : const Icon(Icons.chat_bubble_outline_rounded),
    label: Text(context.l10n.dmMessage),
  );
}

class DirectChatView extends StatefulWidget {
  const DirectChatView({
    super.key,
    required this.id,
    required this.uid,
    required this.peer,
    required this.name,
    required this.avatar,
  });
  final String id, uid, peer, name, avatar;
  @override
  State<DirectChatView> createState() => _DirectChatViewState();
}

class _DirectChatViewState extends State<DirectChatView>
    with RouteAware, WidgetsBindingObserver {
  late final c = DirectChatController(widget.id, widget.uid, widget.peer);
  final text = TextEditingController();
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
    text.dispose();
    super.dispose();
  }

  void profile(String name, String avatar) =>
      showFriendProfile(context, peer: widget.peer, name: name, avatar: avatar);
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: c,
    builder: (context, _) {
      final peer = (c.data?['members'] as Map?)?[widget.peer] as Map?;
      final name = peer?['name'] as String? ?? widget.name;
      final avatar = peer?['avatarId'] as String? ?? widget.avatar;
      final all = {...c.messages, ...c.pending}.entries.toList()
        ..sort((a, b) {
          final time = (b.value['createdAt'] as Timestamp? ?? Timestamp(0, 0))
              .compareTo(a.value['createdAt'] as Timestamp? ?? Timestamp(0, 0));
          return time != 0 ? time : b.key.compareTo(a.key);
        });
      return Scaffold(
        backgroundColor: const Color(0xFFF1F6EC),
        appBar: AppBar(
          backgroundColor: const Color(0xFF102C42),
          foregroundColor: Colors.white,
          title: InkWell(
            onTap: () => profile(name, avatar),
            child: Row(
              children: [
                CharacterAvatar(avatarId: avatar, size: 36),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
        ),
        body: SafeArea(
          child: Column(
            children: [
              if (c.loading) const LinearProgressIndicator(),
              if (c.failed)
                TextButton(
                  onPressed: c.start,
                  child: Text(context.l10n.chatLoadError),
                ),
              if (!c.loading &&
                  c.allowed &&
                  c.policies.length == 4 &&
                  !c.canSend)
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Text(
                    context.l10n.dmRestricted,
                    textAlign: TextAlign.center,
                  ),
                ),
              Expanded(
                child: all.isEmpty
                    ? Center(child: Text(context.l10n.dmEmpty))
                    : ListView.builder(
                        reverse: true,
                        padding: const EdgeInsets.all(16),
                        keyboardDismissBehavior:
                            ScrollViewKeyboardDismissBehavior.onDrag,
                        itemCount: all.length + 1,
                        itemBuilder: (context, i) {
                          if (i == all.length)
                            return c.more
                                ? TextButton(
                                    onPressed: c.paging ? null : c.older,
                                    child: Text(context.l10n.eventLoadMore),
                                  )
                                : const SizedBox.shrink();
                          final entry = all[i];
                          final m = entry.value;
                          final mine = m['senderId'] == widget.uid;
                          final failed = m['error'] != null;
                          final face = Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: InkWell(
                              onTap: mine
                                  ? null
                                  : () => profile(
                                      m['name'] as String? ?? name,
                                      m['avatarId'] as String? ?? avatar,
                                    ),
                              customBorder: const CircleBorder(),
                              child: Container(
                                padding: const EdgeInsets.all(3),
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: mine
                                      ? const Color(0xFFFFE4A0)
                                      : const Color(0xFFDDEFE8),
                                ),
                                child: CharacterAvatar(
                                  avatarId: m['avatarId'] as String?,
                                  size: 30,
                                ),
                              ),
                            ),
                          );
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Row(
                              mainAxisAlignment: mine
                                  ? MainAxisAlignment.end
                                  : MainAxisAlignment.start,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if (!mine) ...[face, const SizedBox(width: 7)],
                                Flexible(
                                  child: ConstrainedBox(
                                    constraints: BoxConstraints(
                                      maxWidth:
                                          MediaQuery.sizeOf(context).width *
                                          .72,
                                    ),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 8,
                                      ),
                                      decoration: BoxDecoration(
                                        color: failed
                                            ? const Color(0xFFFFDAD6)
                                            : mine
                                            ? const Color(0xFFFFE4A0)
                                            : Colors.white,
                                        borderRadius: BorderRadius.circular(18),
                                      ),
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          if (!mine)
                                            Text(
                                              m['name'] as String? ?? name,
                                              style: const TextStyle(
                                                fontSize: 11,
                                                fontWeight: FontWeight.w800,
                                                color: Color(0xFF176F72),
                                              ),
                                            ),
                                          Text(m['text'] as String),
                                          if (mine && !failed)
                                            Icon(
                                              m['sending'] == true
                                                  ? Icons.schedule
                                                  : Icons.check_rounded,
                                              size: 12,
                                              color: const Color(0xFF176F72),
                                            ),
                                          if (failed) ...[
                                            Text(
                                              context.l10n.dmSendFailed,
                                              style: const TextStyle(
                                                fontSize: 11,
                                                color: Colors.red,
                                              ),
                                            ),
                                            TextButton(
                                              onPressed: c.canSend
                                                  ? () => c.send(
                                                      m['text'] as String,
                                                      retryId: entry.key,
                                                    )
                                                  : null,
                                              child: Text(context.l10n.retry),
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                                if (mine) ...[const SizedBox(width: 7), face],
                              ],
                            ),
                          );
                        },
                      ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: TextField(
                        controller: text,
                        enabled: c.canSend,
                        minLines: 1,
                        maxLines: 4,
                        maxLength: 1000,
                        onTapOutside: (_) =>
                            FocusManager.instance.primaryFocus?.unfocus(),
                        decoration: InputDecoration(
                          hintText: context.l10n.pgMessage,
                          counterText: '',
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(24),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton.filled(
                      tooltip: context.l10n.pgSend,
                      onPressed: !c.canSend
                          ? null
                          : () {
                              final value = text.text.trim();
                              if (value.isEmpty) return;
                              text.clear();
                              unawaited(c.send(value));
                            },
                      icon: const Icon(Icons.send_rounded),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}
