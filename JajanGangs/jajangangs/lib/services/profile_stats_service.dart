import 'package:cloud_firestore/cloud_firestore.dart';

class ProfileStatsService {
  /// Counts retained completed memberships without downloading event documents.
  Future<int> completedJajans(String uid) async {
    final result = await FirebaseFirestore.instance
        .collection('jajan_events')
        .where('memberIds', arrayContains: uid)
        .where('state', isEqualTo: 'COMPLETED')
        .count()
        .get()
        .timeout(const Duration(seconds: 15));
    return result.count ?? 0;
  }
}
