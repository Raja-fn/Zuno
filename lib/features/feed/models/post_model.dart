class PostModel {
  final String id;
  final String imageUrl;
  final List<String> imageUrls;
  final String? videoUrl;
  final String caption;
  final String username;
  final String userId;
  final String? handle;
  final DateTime createdAt;

  bool isLiked;
  int likesCount;
  int commentsCount;

  PostModel({
    required this.id,
    required this.imageUrl,
    required this.imageUrls,
    required this.caption,
    required this.username,
    required this.userId,
    required this.createdAt,
    required this.likesCount,
    required this.commentsCount,
    required this.isLiked,
    this.videoUrl,
    this.handle,
  });

  factory PostModel.fromMap(
      Map<String, dynamic> map, {
        String? currentUserId,
      }) {
    final likes = map['likes'] as List? ?? [];

    // Extract user data from joined 'profiles' table if available
    final profileJoin = map['profiles'];
    Map<String, dynamic>? profile;
    if (profileJoin is Map<String, dynamic>) {
      profile = profileJoin;
    } else if (profileJoin is List && profileJoin.isNotEmpty) {
      profile = profileJoin.first as Map<String, dynamic>;
    }

    String username = map['username']?.toString() ?? '';
    String? handle = map['handle']?.toString();
    
    // If username is empty or default, try to get from profile
    if ((username.isEmpty || username == 'User') && profile != null) {
       username = profile['username']?.toString() ?? username;
       handle = profile['handle']?.toString() ?? handle;
    }

    final List<String> imageUrls =
        (map['image_urls'] as List?)
            ?.map((e) => e.toString())
            .toList() ??
            (map['image_url'] != null
                ? [map['image_url'].toString()]
                : []);

    return PostModel(
      id: map['id'].toString(),
      imageUrl: imageUrls.isNotEmpty ? imageUrls.first : '',
      imageUrls: imageUrls,
      videoUrl: map['video_url'], // 🎥
      caption: map['caption'] ?? '',
      username: username.isNotEmpty ? username : 'User',
      userId: map['user_id']?.toString() ?? '',
      handle: handle, 
      createdAt: DateTime.parse(map['created_at']),
      likesCount: map['likes_count'] ?? likes.length,
      isLiked: currentUserId != null &&
          likes.any((l) => l['user_id'] == currentUserId),
      commentsCount: map['comments_count'] ?? 0,
    )
      ..mood = map['mood']; // Optional: parse mood if available
  }
  
  String? mood;
}
