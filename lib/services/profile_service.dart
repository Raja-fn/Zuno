import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:zuno/models/profile_data.dart';

class ProfileService {
  final SupabaseClient _supabase = Supabase.instance.client;

  Future<File?> pickAvatarImage() async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 70,
    );
    if (picked == null) return null;
    return File(picked.path);
  }

  Future<void> uploadAvatar(File file, String userId) async {
    final path = '$userId/avatar.jpg';

    await _supabase.storage.from('avatars').upload(
      path,
      file,
      fileOptions: const FileOptions(upsert: true),
    );

    final avatarUrl =
    _supabase.storage.from('avatars').getPublicUrl(path);

    await _supabase
        .from('profiles')
        .update({'avatar_url': avatarUrl})
        .eq('id', userId);
  }

  Future<ProfileData?> fetchProfile(String userId) async {
    try {
      final res = await _supabase
          .from('profiles')
          .select()
          .eq('id', userId)
          .maybeSingle();

      if (res == null) return null;
      return ProfileData.fromMap(res);
    } catch (e) {
      debugPrint('Error fetching profile for $userId: $e');

      return ProfileData(
        userId: userId,
        username: 'User',
        handle: '@user',
        bio: '',
        city: '',
        college: '',
        avatarUrl: '',
        followersCount: 0,
        followingCount: 0,
      );
    }
  }

  Stream<ProfileData?> streamProfile(String userId) {
    return _supabase
        .from('profiles')
        .stream(primaryKey: ['id'])
        .eq('id', userId)
        .map((data) => data.isEmpty ? null : ProfileData.fromMap(data.first));
  }

  Future<bool> hasProfile() async {
    final user = _supabase.auth.currentUser;
    if (user == null) return false;
    
    try {
      final res = await _supabase
          .from('profiles')
          .select('id')
          .eq('id', user.id)
          .maybeSingle();
      
      return res != null;
    } catch (e) {
      return false;
    }
  }

  Future<void> updateProfile({
    required String username,
    String? handle,
    required String bio,
    required String city,
    required String college,
    String? userId,
  }) async {
    final uid = userId ?? _supabase.auth.currentUser?.id;
    if (uid == null) {
      throw Exception('No userId available to update profile');
    }

    final userHandle = handle ?? _generateHandleFromUsername(username);

    await _supabase.from('profiles').update({
      'username': username,
      'handle': userHandle,
      'bio': bio,
      'city': city,
      'college': college,
    }).eq('id', uid);
  }

  String _generateHandleFromUsername(String username) {
    if (username.isEmpty) return '';
    // Remove spaces, special chars, convert to lowercase, add @ prefix
    return '@${username.replaceAll(RegExp(r'[^a-zA-Z0-9]'), '').toLowerCase()}';
  }

  Future<bool> isFollowing(String currentUserId, String targetUserId) async {
    try {
      final res = await _supabase
          .from('follows')
          .select('id')
          .eq('follower_id', currentUserId)
          .eq('following_id', targetUserId)
          .maybeSingle();
      return res != null;
    } catch (e) {
      debugPrint('Error checking following status: $e');
      return false;
    }
  }

  Future<void> toggleFollow(String currentUserId, String targetUserId) async {
    final following = await isFollowing(currentUserId, targetUserId);
    
    try {
      if (following) {
        // Unfollow: remove relation
        await _supabase
            .from('follows')
            .delete()
            .eq('follower_id', currentUserId)
            .eq('following_id', targetUserId);

        // Update own following count
        try {
          final profile = await _supabase.from('profiles').select('following_count').eq('id', currentUserId).maybeSingle();
          if (profile != null) {
            int count = (profile['following_count'] ?? 0);
            await _supabase.from('profiles').update({'following_count': count > 0 ? count - 1 : 0}).eq('id', currentUserId);
          }
        } catch (e) {
          debugPrint('Error updating own following count: $e');
        }

        // Update target followers count
        try {
          final profile = await _supabase.from('profiles').select('followers_count').eq('id', targetUserId).maybeSingle();
          if (profile != null) {
            int count = (profile['followers_count'] ?? 0);
            await _supabase.from('profiles').update({'followers_count': count > 0 ? count - 1 : 0}).eq('id', targetUserId);
          }
        } catch (e) {
          debugPrint('Error updating target followers count: $e');
        }
      } else {
        // Follow: create relation
        await _supabase.from('follows').insert({
          'follower_id': currentUserId,
          'following_id': targetUserId,
        });

        // Update own following count
        try {
          final profile = await _supabase.from('profiles').select('following_count').eq('id', currentUserId).maybeSingle();
          if (profile != null) {
            int count = (profile['following_count'] ?? 0);
            await _supabase.from('profiles').update({'following_count': count + 1}).eq('id', currentUserId);
          }
        } catch (e) {
          debugPrint('Error updating own following count: $e');
        }

        // Update target followers count
        try {
          final profile = await _supabase.from('profiles').select('followers_count').eq('id', targetUserId).maybeSingle();
          if (profile != null) {
            int count = (profile['followers_count'] ?? 0);
            await _supabase.from('profiles').update({'followers_count': count + 1}).eq('id', targetUserId);
          }
        } catch (e) {
          debugPrint('Error updating target followers count: $e');
        }
      }
    } catch (e) {
      debugPrint('Error in toggleFollow: $e');
      rethrow;
    }
  }
}
