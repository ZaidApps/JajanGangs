# Private conversations

Deploy the canonical firestore.rules and firestore.indexes.json before running this feature. Index: direct_chats collection, memberIds Array contains, updatedAt Descending. The admin deployment copies are synchronized; the admin client does not gain access to private messages.

Entry points: another user's profile Message button, sender avatars in event/permanent/private messages, and Chats > Private. The composer uses the permanent-gang cream/navy/gold style, optimistic messages, confirmed-send check marks, failure retry with the same ID, and iOS outside-tap/drag keyboard dismissal.

Edit Profile has an automatically saved Only friends can message me switch. Missing settings mean everyone. The recipient's current setting and either direction of blocking are checked by Firestore rules for room creation and every message. Switching settings or blocking stops future messages; previous history remains readable to the two participants. The UI watches four small permission documents only while the private chat is open. No public profile read access was added.

Schema: direct_chats/{id} stores two immutable member IDs, display snapshots, latest-message preview and each user's own read cursor. messages/{id} stores immutable messages. users/{uid}/direct_links/{peer} maps both endpoints to one room. Both create-only links and the room are written atomically, so concurrent starts resolve to the same conversation. Sender name/avatar are checked against the sender's profile on every message. A recipient's initial display snapshot may be older; they refresh their own snapshot when sending.

Inbox: one bounded room-preview listener (20 per page); older pages on demand. No message listeners in the inbox. Selected chat: recent 30 messages with additional pages on demand, plus room and permission listeners. Private chat and inbox listeners stop when another route covers the screen, when the app backgrounds, and on disposal. In-app unread dots reflect latest-message IDs. Check marks indicate successful send, not recipient read. Automatic device push remains deferred; no Cloud Functions or billing-only backend added.

The client catches send timeouts and keeps a stable message ID for retry; a late confirmed snapshot removes failure state. Failed outgoing drafts are held in screen memory, not persisted after closing the conversation. Manually deleting/hiding private chats is not part of this change.

All labels/errors support English and Indonesian. Source reviewed and formatted; no tests, analyzer, builds or devices run at the user's request.
