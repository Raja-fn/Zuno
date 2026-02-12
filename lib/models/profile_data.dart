import 'package:flutter/foundation.dart';

class ProfileData {
  final String userId;
  final String username;
  final String handle; // Special user ID like @username
  final String bio;
  final String city;
  final String college;
  final String avatarUrl;
  final int followersCount;
  final int followingCount;

  ProfileData({
    required this.userId,
    required this.username,
    required this.handle,
    required this.bio,
    required this.city,
    required this.college,
    required this.avatarUrl,
    required this.followersCount,
    required this.followingCount,
  });

  factory ProfileData.fromMap(Map<String, dynamic> map) {
    try {
      final uid = (map['user_id'] ?? map['id'] ?? '').toString();
      final username = map['username'] ?? '';
      // Handle can be stored in database or generated from username
      final handle = map['handle'] ?? map['user_handle'] ?? _generateHandleFromUsername(username);
      
      return ProfileData(
        userId: uid,
        username: username,
        handle: handle,
        bio: map['bio'] ?? '',
        city: map['city'] ?? '',
        college: map['college'] ?? '',
        avatarUrl: map['avatar_url'] ?? '',
        followersCount: (map['followers_count'] ?? 0) is int 
            ? (map['followers_count'] ?? 0) as int
            : int.tryParse((map['followers_count'] ?? 0).toString()) ?? 0,
        followingCount: (map['following_count'] ?? 0) is int
            ? (map['following_count'] ?? 0) as int
            : int.tryParse((map['following_count'] ?? 0).toString()) ?? 0,
      );
    } catch (e) {
      // Return a default profile if parsing fails
      debugPrint('Error parsing ProfileData: $e');
      return ProfileData(
        userId: (map['user_id'] ?? map['id'] ?? '').toString(),
        username: map['username'] ?? 'User',
        handle: _generateHandleFromUsername(map['username'] ?? 'user'),
        bio: '',
        city: '',
        college: '',
        avatarUrl: '',
        followersCount: 0,
        followingCount: 0,
      );
    }
  }

  // Generate handle from username if not provided
  static String _generateHandleFromUsername(String username) {
    if (username.isEmpty) return '';
    // Remove spaces, convert to lowercase, add @ prefix
    return '@${username.replaceAll(' ', '').toLowerCase()}';
  }

  Map<String, dynamic> toMap() {
    return {
      'user_id': userId,
      'username': username,
      'handle': handle,
      'bio': bio,
      'city': city,
      'college': college,
      'avatar_url': avatarUrl,
      'followers_count': followersCount,
      'following_count': followingCount,
    };
  }
}
