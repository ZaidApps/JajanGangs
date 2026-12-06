# Profile and chat refresh

Publish firestore.rules and deploy firestore.indexes.json before using the new avatars, food categories and completed count. The new collection index is jajan_events: memberIds Array contains + state Ascending (collection scope).

Six bundled cute portraits supplement existing anime IDs. Existing profiles and historical category values remain supported. New events offer Anything, Fast Food, Dessert, Healthy Food, Drinks and Street Food.

The own-profile completed count runs one count aggregation when its sheet opens, with explicit retry and no listener. It counts retained COMPLETED events where the user is a member, not deleted events and not merely expired events. Counting does incur Firestore aggregate usage. Rules allow members to query their own completed events for aggregation without the normal 20-document page limit; no other users' private membership data is granted.

Chat history now includes expired and completed retained events, paginated 20 at a time. Manually hidden chats remain hidden; deleted events cannot be recovered. Historical conversations remain read only. No extra message subscriptions were introduced.

Text inputs explicitly dismiss focus on outside touch, including iOS; event/chat scrolling also dismisses the keyboard. No tests, analyzer, builds or device runs were performed.

Avatar artwork was generated with the built-in image generation tool: single cute chibi food/animal portrait, pastel lavender background, circular crop safe, no text; exported to 512px WebP. Original generated PNGs remain in the Codex generated_images directory.
