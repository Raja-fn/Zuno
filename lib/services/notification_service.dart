import 'package:supabase_flutter/supabase_flutter.dart';

class NotificationService {
  final _supabase = Supabase.instance.client;

  Future<List<Map<String, dynamic>>> fetchNotifications() async {
    final userId = _supabase.auth.currentUser?.id;
    if (userId == null) return [];

    final res = await _supabase
        .from('notifications')
        .select('*, actor:profiles(id, username)')
        .eq('user_id', userId)
        .order('created_at', ascending: false);

    return List<Map<String, dynamic>>.from(res);
  }

  /// Realtime stream of notifications with actor profiles
  Stream<List<Map<String, dynamic>>> streamNotifications() {
    final userId = _supabase.auth.currentUser?.id;
    if (userId == null) {
      return Stream.value([]);
    }

    return _supabase
        .from('notifications')
        .stream(primaryKey: ['id'])
        .eq('user_id', userId)
        .order('created_at', ascending: false)
        .asyncMap((data) async {
      // Fetch actor profiles for each notification
      final List<Map<String, dynamic>> notifications = [];
      
      for (var notification in data) {
        // Try different possible column names for actor
        final actorId = notification['actor_id'] ?? 
                       notification['user_id'] ?? 
                       notification['from_user_id'] ??
                       notification['sender_id'];
        final Map<String, dynamic> notifMap = Map<String, dynamic>.from(notification);
        
        if (actorId != null && actorId.toString().isNotEmpty) {
          try {
            final profileRes = await _supabase
                .from('profiles')
                .select('id, username, handle, avatar_url')
                .eq('id', actorId.toString())
                .maybeSingle();
            
            notifMap['actor'] = profileRes;
            notifMap['actor_id'] = actorId.toString(); // Ensure actor_id is always set
          } catch (e) {
            // If profile fetch fails, continue without actor data
            notifMap['actor'] = null;
          }
        } else {
          notifMap['actor'] = null;
        }
        notifications.add(notifMap);
      }
      
      return notifications;
    });
  }

  Future<void> markAsRead(String id) async {
    await _supabase
        .from('notifications')
        .update({'is_read': true})
        .eq('id', id);
  }

  Future<void> markAllAsRead() async {
    final userId = _supabase.auth.currentUser?.id;
    if (userId == null) return;

    await _supabase
        .from('notifications')
        .update({'is_read': true})
        .eq('user_id', userId)
        .eq('is_read', false);
  }

  Future<int> getUnreadCount() async {
    final userId = _supabase.auth.currentUser?.id;
    if (userId == null) return 0;

    final res = await _supabase
        .from('notifications')
        .select('id')
        .eq('user_id', userId)
        .eq('is_read', false);

    return res.length;
  }
}
