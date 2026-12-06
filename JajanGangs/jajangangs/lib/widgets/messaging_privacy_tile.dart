import 'package:flutter/material.dart';

import '../l10n/l10n.dart';
import '../services/direct_chat_service.dart';

class MessagingPrivacyTile extends StatefulWidget {
  const MessagingPrivacyTile({super.key, required this.uid});
  final String uid;
  @override
  State<MessagingPrivacyTile> createState() => _MessagingPrivacyTileState();
}

class _MessagingPrivacyTileState extends State<MessagingPrivacyTile> {
  bool loading = true, saving = false, friendsOnly = false, failed = false;
  final service = DirectChatService();
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    setState(() {
      loading = true;
      failed = false;
    });
    try {
      final doc = await service
          .settings(widget.uid)
          .get()
          .timeout(const Duration(seconds: 15));
      if (mounted)
        setState(() => friendsOnly = doc.data()?['audience'] == 'friends');
    } catch (_) {
      if (mounted) setState(() => failed = true);
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> change(bool value) async {
    setState(() => saving = true);
    try {
      await service.setPrivacy(widget.uid, value);
      if (mounted) setState(() => friendsOnly = value);
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(context.l10n.dmPrivacyFailed)));
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Card(
    color: const Color(0xFFECE6FF),
    child: Column(
      children: [
        if (loading || saving) const LinearProgressIndicator(),
        SwitchListTile(
          secondary: const Icon(Icons.mark_chat_read_outlined),
          title: Text(context.l10n.dmFriendsOnly),
          subtitle: Text(
            friendsOnly
                ? context.l10n.dmFriendsHint
                : context.l10n.dmEveryoneHint,
          ),
          value: friendsOnly,
          onChanged: loading || saving || failed ? null : change,
        ),
        if (failed)
          TextButton(onPressed: load, child: Text(context.l10n.retry)),
      ],
    ),
  );
}
