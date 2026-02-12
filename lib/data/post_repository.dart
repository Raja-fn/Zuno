import '../models/post_data.dart';

class PostRepository {
  static final List<PostData> posts = [
    PostData(
      id: "1",
      username: "Aman",
      caption: "Great day in the city!",
      time: "2h ago",
      imageUrl: "https://picsum.photos/400/300?1",
      likes: 120,
      comments: 30,
      community: CommunityType.city,
    ),
    PostData(
      id: "2",
      username: "Riya",
      caption: "College life!",
      time: "1h ago",
      imageUrl: "https://picsum.photos/400/300?2",
      likes: 95,
      comments: 18,
      community: CommunityType.college,
    ),
    PostData(
      id: "3",
      username: "Rahul",
      caption: "Festival vibes!",
      time: "Just now",
      imageUrl: "https://picsum.photos/400/300?3",
      likes: 210,
      comments: 55,
      community: CommunityType.festival,
    ),
    PostData(
      id: "4",
      username: "Neha",
      caption: "City lights",
      time: "5m ago",
      imageUrl: "https://picsum.photos/400/300?4",
      likes: 60,
      comments: 12,
      community: CommunityType.city,
    ),
  ];

  static List<PostData> getAll() => posts;

  static List<PostData> getByCommunity(CommunityType type) {
    return posts.where((p) => p.community == type).toList();
  }
}
