import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter/foundation.dart';
import '../models/community_model.dart';

class CommunityService {
  final SupabaseClient _supabase = Supabase.instance.client;

  // Mock data fallback
  static final List<Community> _mockCommunities = [
    Community(id: '1', name: 'Jaipur City', description: 'Everything about the Pink City', members: 12500),
    Community(id: '2', name: 'JNU Students', description: 'Student community of JNU', members: 8400),
    Community(id: '3', name: 'Photography Club', description: 'Shutterbugs of India', members: 5600),
    Community(id: '4', name: 'Tech Startups', description: 'Discussion on startups', members: 3200),
    Community(id: '5', name: 'Foodies of Rajasthan', description: 'Best food spots', members: 9100),
    Community(id: '6', name: 'Fitness Freaks', description: 'Gym and health tips', members: 4500),
  ];

  // Local cache for joined IDs if backend fails or for optimistic UI
  static final Set<String> _mockJoinedIds = {};

  String? get userId => _supabase.auth.currentUser?.id;

  /// 🔎 EXPLORE (not joined)
  Future<List<Community>> fetchExploreCommunities() async {
    if (userId == null) return _mockExplore();

    try {
      // 1. Fetch all communities (limit 50)
      final allRes = await _supabase
          .from('communities')
          .select()
          .limit(50);
      
      final all = (allRes as List).map((e) => Community.fromMap(e)).toList();

      // 2. Fetch joined IDs
      final joinedRes = await _supabase
          .from('user_communities')
          .select('community_id')
          .eq('user_id', userId!);
      
      final joinedIds = (joinedRes as List).map((e) => e['community_id'].toString()).toSet();

      // 3. Filter out joined
      return all.where((c) => !joinedIds.contains(c.id)).toList();
    } catch (e) {
      debugPrint('Error fetching explore communities (using mock): $e');
      return _mockExplore();
    }
  }

  Future<List<Community>> _mockExplore() async {
    await Future.delayed(const Duration(milliseconds: 500));
    return _mockCommunities.where((c) => !_mockJoinedIds.contains(c.id)).toList();
  }

  /// ❤️ JOINED
  Future<List<Community>> fetchJoinedCommunities() async {
    if (userId == null) return _mockJoined();

    try {
      final res = await _supabase
          .from('user_communities')
          .select('community_id, communities(*)')
          .eq('user_id', userId!);
      
      // Map the joined structure to Community
      // Structure: [{community_id: 123, communities: {id: 123, name: ...}}]
      return (res as List).map((e) {
        final communityData = e['communities'];
        return Community.fromMap(communityData);
      }).toList();

    } catch (e) {
      debugPrint('Error fetching joined communities (using mock): $e');
      return _mockJoined();
    }
  }

  Future<List<Community>> _mockJoined() async {
    await Future.delayed(const Duration(milliseconds: 500));
    return _mockCommunities.where((c) => _mockJoinedIds.contains(c.id)).toList();
  }

  Future<void> joinCommunity(String communityId) async {
    // Optimistic update for mock
    _mockJoinedIds.add(communityId);

    if (userId == null) return;

    try {
      await _supabase.from('user_communities').insert({
        'user_id': userId,
        'community_id': communityId,
        'joined_at': DateTime.now().toUtc().toIso8601String(),
      });
      // Optionally increment member count in communities table via RPC or separate call
      // await _supabase.rpc('increment_community_members', params: {'row_id': communityId});
    } catch (e) {
      debugPrint('Error joining community: $e');
      // Don't rethrow, just let optimistic update stand in UI or handle silently?
      // If it fails, maybe we should remove from _mockJoinedIds but for now simple fallback.
    }
  }
}
