import 'package:flutter/material.dart';
import 'package:zuno/models/community_model.dart';
import 'package:zuno/features/feed/models/post_model.dart';
import 'package:zuno/services/post_service.dart';
import 'package:zuno/shared/post_card.dart';

class CommunityFeedScreen extends StatefulWidget {
  final Community community;
  const CommunityFeedScreen({Key? key, required this.community}) : super(key: key);

  @override
  State<CommunityFeedScreen> createState() => _CommunityFeedScreenState();
}

class _CommunityFeedScreenState extends State<CommunityFeedScreen> {
  List<PostModel> _posts = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadPosts();
  }

  Future<void> _loadPosts() async {
    try {
      final posts = await PostService().fetchPostsByCommunity(widget.community.name);
      if (mounted) {
        setState(() {
          _posts = posts;
          _loading = false;
        });
      }
    } catch (e) {
      debugPrint('Error loading community posts: $e');
      if (mounted) {
        setState(() {
          _loading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.community.name),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        elevation: 0,
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _posts.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.forum_outlined, size: 64, color: Colors.grey.shade300),
                      const SizedBox(height: 16),
                      Text(
                        'No posts in ${widget.community.name} yet',
                        style: TextStyle(color: Colors.grey.shade600, fontSize: 16),
                      ),
                    ],
                  ),
                )
              : ListView.builder(
                  itemCount: _posts.length,
                  itemBuilder: (context, index) {
                    return PostCard(post: _posts[index]);
                  },
                ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () {
          // Navigate to create post with pre-selected topic?
          // For now just show snackbar or basic compose
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Posting to community coming soon!')),
          );
        },
        label: const Text('Post'),
        icon: const Icon(Icons.edit),
        backgroundColor: Colors.blueAccent,
      ),
    );
  }
}
