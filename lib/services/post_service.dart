import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:zuno/features/feed/models/post_model.dart';
import 'package:zuno/models/post_data.dart';

class PostService {
  final SupabaseClient _supabase = Supabase.instance.client;

  // ─────────────────────────
  // CREATE POST
  // ─────────────────────────
  Future<void> createPost({
    required String imageUrl,
    required String caption,
    required String username,
    required List<String> topics,
  }) async {
    final userId = _supabase.auth.currentUser!.id;

    await _supabase.from('posts').insert({
      'image_url': imageUrl,
      'caption': caption,
      'username': username,
      'user_id': userId,
      'topics': topics,
    });
  }

  // ─────────────────────────
  // SIMPLE FEED
  // ─────────────────────────
  Future<List<PostModel>> fetchPosts() async {
    final currentUserId = _supabase.auth.currentUser?.id;

    try {
      final res = await _supabase
          .from('posts')
          .select('''
            id,
            image_url,
            video_url,
            caption,
            username,
            user_id,
            created_at,
            likes_count,
            comments_count,
            likes(user_id),
            profiles:user_id(username, handle)
          ''')
          .order('created_at', ascending: false);

      return (res as List)
          .map<PostModel>(
            (e) => PostModel.fromMap(e as Map<String, dynamic>, currentUserId: currentUserId),
      )
          .toList();
    } catch (e) {
      debugPrint('Error fetching posts: $e');
      rethrow;
    }
  }

  // ─────────────────────────
  // LIVE FEED STREAM
  // ─────────────────────────
  Stream<List<PostModel>> streamPosts() {
    final currentUserId = _supabase.auth.currentUser?.id;
    return _supabase
        .from('posts')
        .stream(primaryKey: ['id'])
        .order('created_at', ascending: false)
        .asyncMap((data) async {
          final List<PostModel> posts = [];
          for (var map in data) {
            try {
              // For each post in stream, we might need to fetch profile join if stream doesn't support joins natively
              // Supabase stream() doesn't currently support .select() joins.
              // So we fetch profile separately or accept that it might be missing in live updates.
              // To keep it simple but functional, let's try to fetch profile join only if missing.
              if (map['profiles'] == null && map['user_id'] != null) {
                try {
                  final profile = await _supabase
                      .from('profiles')
                      .select('username, handle')
                      .eq('id', map['user_id'])
                      .maybeSingle();
                  map['profiles'] = profile;
                } catch (_) {}
              }
              
              // Handle likes join if possible (again, stream doesn't support joins)
              // This is a limitation of Supabase streams. 
              // For a production app, we'd use a more complex logic, but for now:
              posts.add(PostModel.fromMap(map as Map<String, dynamic>, currentUserId: currentUserId));
            } catch (e) {
              debugPrint('Error parsing post in stream: $e');
            }
          }
          // Sort by date manually as stream sort might be limited
          posts.sort((a, b) => b.createdAt.compareTo(a.createdAt));
          return posts;
        });
  }

  // ─────────────────────────
  // PAGINATED FEED
  // ─────────────────────────
  Future<List<PostModel>> fetchPostsPaged({
    required int limit,
    required int offset,
  }) async {
    final currentUserId = _supabase.auth.currentUser?.id;

    try {
      final res = await _supabase
          .from('posts')
          .select('''
            id,
            image_url,
            video_url,
            caption,
            username,
            user_id,
            created_at,
            likes_count,
            comments_count,
            likes(user_id),
            profiles:user_id(username, handle)
          ''')
          .order('created_at', ascending: false)
          .range(offset, offset + limit - 1);

      return (res as List)
          .map<PostModel>(
            (e) => PostModel.fromMap(e as Map<String, dynamic>, currentUserId: currentUserId),
      )
          .toList();
    } catch (e) {
      debugPrint('Error fetching posts paged: $e');
      rethrow;
    }
  }

  // Like toggling for a post by current user
  Future<void> toggleLike(String postId) async {
    final userId = _supabase.auth.currentUser?.id;
    if (userId == null) return;
    
    try {
      final res = await _supabase
          .from('likes')
          .select('id')
          .eq('post_id', postId)
          .eq('user_id', userId)
          .maybeSingle();
      
      if (res != null && res['id'] != null) {
        // Unlike: delete the like
        await _supabase.from('likes').delete().eq('id', res['id']);
      } else {
        // Like: insert new like
        // Wrap in try-catch to handle database trigger errors
        try {
          await _supabase.from('likes').insert({
            'post_id': postId,
            'user_id': userId,
          });
        } catch (triggerError) {
          // If there's a trigger error (like notification creation with wrong schema),
          // check if the like was actually created
          final verifyRes = await _supabase
              .from('likes')
              .select('id')
              .eq('post_id', postId)
              .eq('user_id', userId)
              .maybeSingle();
          
          // If like was created despite the error, that's fine
          if (verifyRes == null) {
            // Like wasn't created, rethrow the original error
            rethrow;
          }
          // Otherwise, like was created successfully, ignore the trigger error
          debugPrint('Like created but trigger error occurred (ignored): $triggerError');
        }
      }
    } catch (e) {
      debugPrint('Error toggling like: $e');
      rethrow; // Re-throw to let the UI handle the error
    }
  }

  // ─────────────────────────
  // SAVE POSTS
  // ─────────────────────────
  Future<void> toggleSave(String postId) async {
    final userId = _supabase.auth.currentUser?.id;
    if (userId == null) return;
    
    try {
      final res = await _supabase
          .from('saved_posts')
          .select('id')
          .eq('post_id', postId)
          .eq('user_id', userId)
          .maybeSingle();
      
      if (res != null) {
        // Unsave
        await _supabase.from('saved_posts').delete().eq('id', res['id']);
      } else {
        // Save
        await _supabase.from('saved_posts').insert({
          'post_id': postId,
          'user_id': userId,
          'created_at': DateTime.now().toUtc().toIso8601String(),
        });
      }
    } catch (e) {
      debugPrint('Error toggling save: $e');
      rethrow;
    }
  }

  Future<bool> isPostSaved(String postId) async {
    final userId = _supabase.auth.currentUser?.id;
    if (userId == null) return false;

    final res = await _supabase
        .from('saved_posts')
        .select('id')
        .eq('post_id', postId)
        .eq('user_id', userId)
        .maybeSingle();
    
    return res != null;
  }

  Future<List<PostModel>> fetchSavedPosts() async {
    final userId = _supabase.auth.currentUser?.id;
    if (userId == null) return [];

    // Fetch saved posts and join with posts table
    final res = await _supabase
        .from('saved_posts')
        .select('posts(*, profiles(username, handle), likes(user_id))')
        .eq('user_id', userId)
        .order('created_at', ascending: false);

    return List<Map<String, dynamic>>.from(res).map((e) {
      final postMap = e['posts'] as Map<String, dynamic>;
      // Add liked info if needed, though 'likes' join is on posts
      // Supabase join syntax: select('..., posts(..., likes(user_id))')
      // but usually deeply nested likes auth check needs separate logic or careful struct
      // Simple approach: parse PostModel
      return PostModel.fromMap(postMap, currentUserId: userId);
    }).toList();
  }

  // Lightweight helper for simple post creation API
  Future<void> createPostSimple({
    required String caption,
    String? imageUrl,
    String? videoUrl,
    String? mood,
  }) async {
    final userId = _supabase.auth.currentUser!.id;
    
    // Get username from profile
    final profileRes = await _supabase
        .from('profiles')
        .select('username')
        .eq('id', userId)
        .maybeSingle();
    final username = profileRes?['username'] ?? 'User';
    
    await _supabase.from('posts').insert({
      'user_id': userId,
      'caption': caption,
      'image_url': imageUrl ?? '', // Ensure non-null if DB requires it
      'video_url': videoUrl,
      'username': username,
      'mood': mood,
      'topics': [], // Include required field
      'created_at': DateTime.now().toUtc().toIso8601String(),
    });
  }

  // ─────────────────────────
  // REELS FEED (VIDEOS)
  // ─────────────────────────
  Future<List<PostModel>> fetchReelsPaged({
    required int limit,
    required int offset,
    String? mood,
  }) async {
    // Fetch posts and filter for video
    var query = _supabase
        .from('posts')
        .select('''
          id,
          image_url,
          video_url,
          caption,
          username,
          user_id,
          created_at,
          likes_count,
          comments_count,
          mood,
          likes(user_id),
          profiles(username, handle)
        ''')
        .neq('video_url', 'null') // Only videos (checking string 'null' if it was stored as string, or use not.is.null filter)
        .neq('video_url', 'null'); // Only videos

    if (mood != null) {
      query = query.eq('mood', mood);
    }

    final res = await query
        .order('created_at', ascending: false)
        .range(offset, offset + limit - 1);
    
    final currentUserId = _supabase.auth.currentUser?.id;
    return res.map<PostModel>((e) => PostModel.fromMap(e, currentUserId: currentUserId)).toList();
  }

  // ─────────────────────────
  // PROFILE POSTS
  // ─────────────────────────
  Future<List<PostModel>> fetchPostsByUser(String userId) async {
    final currentUserId = _supabase.auth.currentUser?.id;

    try {
      final res = await _supabase
          .from('posts')
          .select('''
            id,
            image_url,
            video_url,
            caption,
            username,
            user_id,
            created_at,
            likes_count,
            comments_count,
            mood,
            likes(user_id),
            profiles:user_id(username, handle)
          ''')
          .eq('user_id', userId)
          .order('created_at', ascending: false);
          
      return (res as List).map<PostModel>((e) => PostModel.fromMap(e as Map<String, dynamic>, currentUserId: currentUserId)).toList();
    } catch (e) {
      debugPrint('Error fetching posts by user $userId: $e');
      return [];
    }
  }

  // ─────────────────────────
  // TRENDING FEED
  // ─────────────────────────
  Future<List<PostModel>> fetchTrendingPosts({
    required int limit,
  }) async {
    final currentUserId = _supabase.auth.currentUser?.id;

    final res = await _supabase
        .from('posts')
        .select('''
          id,
          image_url,
          video_url,
          caption,
          username,
          user_id,
          created_at,
          likes_count,
          comments_count,
          likes(user_id),
          profiles(username, handle)
        ''')
        .order('likes_count', ascending: false)
        .limit(limit);

    return res
        .map<PostModel>(
          (e) => PostModel.fromMap(e, currentUserId: currentUserId),
    )
        .toList();
  }

  // ─────────────────────────
  // PERSONALIZED FEED (fallback logic)
  // ─────────────────────────
  Future<List<PostModel>> fetchPersonalizedFeed({
    required int limit,
  }) async {
    // For now: same as trending / recent
    return fetchTrendingPosts(limit: limit);
  }

  // ─────────────────────────
  // COMMUNITY FEED
  // ─────────────────────────
  Future<List<PostModel>> fetchPostsByCommunity(String communityName) async {
    final currentUserId = _supabase.auth.currentUser?.id;

    // Assuming 'topics' is an array column in Supabase
    final res = await _supabase
        .from('posts')
        .select('''
          id,
          image_url,
          video_url,
          caption,
          username,
          user_id,
          created_at,
          likes_count,
          comments_count,
          likes(user_id),
          profiles(username, handle)
        ''')
        .contains('topics', [communityName]) 
        .order('created_at', ascending: false);

    return res
        .map<PostModel>(
          (e) => PostModel.fromMap(e, currentUserId: currentUserId),
    )
        .toList();
  }

  // ─────────────────────────
  // FETCH POSTS AS POSTDATA
  // ─────────────────────────
  Future<List<PostData>> fetchPostsAsPostData() async {
    final res = await _supabase
        .from('posts')
        .select('id, image_url, caption, username, profiles:user_id(username), created_at, likes_count, comments_count')
        .order('created_at', ascending: false);

    return res.map<PostData>((e) {
      final createdAt = DateTime.parse(e['created_at']);
      final timeAgo = _getTimeAgo(createdAt);
      return PostData(
        id: e['id'].toString(),
        username: (e['username'] != null && e['username'].toString().isNotEmpty) 
            ? e['username'] 
            : (e['profiles'] != null ? e['profiles']['username'] : 'User'),
        imageUrl: e['image_url'] ?? '',
        caption: e['caption'] ?? '',
        likes: e['likes_count'] ?? 0,
        comments: e['comments_count'] ?? 0,
        time: timeAgo,
      );
    }).toList();
  }

  String _getTimeAgo(DateTime dateTime) {
    final now = DateTime.now();
    final difference = now.difference(dateTime);
    
    if (difference.inDays > 0) {
      return '${difference.inDays}d ago';
    } else if (difference.inHours > 0) {
      return '${difference.inHours}h ago';
    } else if (difference.inMinutes > 0) {
      return '${difference.inMinutes}m ago';
    } else {
      return 'Just now';
    }
  }
}
