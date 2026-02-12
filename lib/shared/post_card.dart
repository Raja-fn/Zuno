import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:video_player/video_player.dart';
import 'package:zuno/services/post_service.dart';
import 'package:zuno/services/profile_service.dart';
import 'package:zuno/features/comments/models/comment_bottom_sheet.dart';
import 'package:zuno/features/profile/profile_screen.dart';
import 'package:zuno/core/design/zuno_colors.dart';
import 'package:zuno/features/feed/widgets/share_bottom_sheet.dart';
import 'package:zuno/models/profile_data.dart';

class PostCard extends StatefulWidget {
  final dynamic post;
  const PostCard({Key? key, required this.post}) : super(key: key);

  @override
  State<PostCard> createState() => _PostCardState();
}

class _PostCardState extends State<PostCard> {
  bool _liked = false;
  int _likes = 0;
  int _comments = 0;
  int _vibes = 0;
  String _postId = '';
  String _authorId = '';
  bool _isOwner = false;
  bool _isFollowing = false;
  VideoPlayerController? _videoController;
  bool _isVideoPlaying = false;

  bool _saved = false;

  @override
  void initState() {
    super.initState();
    _loadPostData();
    _initializeVideoIfNeeded();
    _checkIsSaved();
  }

  Future<void> _checkIsSaved() async {
     if (_postId.isEmpty) return;
     try {
       final s = await PostService().isPostSaved(_postId);
       if (mounted) setState(() => _saved = s);
     } catch (e) {
       debugPrint('Error checking saved status: $e');
     }
  }

  Future<void> _toggleSave() async {
    if (_postId.isEmpty) return;
    setState(() => _saved = !_saved);
    try {
      await PostService().toggleSave(_postId);
    } catch (e) {
      if (mounted) setState(() => _saved = !_saved);
      debugPrint('Error saving post: $e');
    }
  }

  void _initializeVideoIfNeeded() {
    final p = widget.post as dynamic;
    String videoUrl = '';
    
    if (p is Map) {
      videoUrl = p['video_url'] ?? p['videoUrl'] ?? '';
    } else {
      videoUrl = p.videoUrl ?? '';
    }
    
    if (videoUrl.isNotEmpty && videoUrl.trim().isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _initializeVideo(videoUrl);
        }
      });
    }
  }

  @override
  void dispose() {
    _videoController?.dispose();
    super.dispose();
  }

  void _loadPostData() {
    final p = widget.post;
    try {
      if (p is Map) {
        _postId = '${p['id'] ?? p['post_id'] ?? ''}';
        _likes = (p['likes_count'] ?? p['likesCount'] ?? 0) as int;
        _comments = (p['comments_count'] ?? p['commentsCount'] ?? 0) as int;
        _vibes = (p['vibe_count'] ?? p['vibes'] ?? 0) as int;
        _authorId = '${p['user_id'] ?? p['userId'] ?? ''}';
        _liked = (p['liked'] ?? false) as bool;
      } else {
        // PostModel object
        _postId = p.id ?? '';
        _likes = p.likesCount;
        _comments = p.commentsCount;
        _vibes = 0;
        _authorId = p.userId ?? '';
        _liked = p.isLiked;
      }
    } catch (e) {
      debugPrint('Error loading post data: $e');
    }
    
    final current = Supabase.instance.client.auth.currentUser?.id;
    _isOwner = current != null && _authorId.isNotEmpty && current == _authorId;
    if (!_isOwner && _authorId.isNotEmpty && current != null) {
      ProfileService().isFollowing(current, _authorId).then((v) {
        if (!mounted) return;
        setState(() => _isFollowing = v);
      });
    }
  }

  void _initializeVideo(String videoUrl) {
    if (videoUrl.isEmpty || videoUrl.trim().isEmpty) {
      debugPrint('Empty video URL provided');
      return;
    }
    
    try {
      debugPrint('Initializing video: $videoUrl');
      _videoController?.dispose();
      _videoController = VideoPlayerController.network(videoUrl);
      
      _videoController!.initialize().then((_) {
        if (mounted && _videoController != null && _videoController!.value.isInitialized) {
          debugPrint('Video initialized successfully');
          // Auto-play video when initialized
          _videoController!.play().then((_) {
            if (mounted) {
              setState(() {
                _isVideoPlaying = true;
              });
            }
          }).catchError((playError) {
            debugPrint('Error playing video: $playError');
            if (mounted) {
              setState(() {
                _isVideoPlaying = false;
              });
            }
          });
        } else {
          debugPrint('Video controller not initialized properly');
        }
        if (mounted) {
          setState(() {});
        }
      }).catchError((error) {
        debugPrint('Error initializing video: $error');
        if (mounted) {
          setState(() {
            _videoController = null;
            _isVideoPlaying = false;
          });
        }
      });
    } catch (e) {
      debugPrint('Exception initializing video: $e');
      if (mounted) {
        setState(() {
          _videoController = null;
          _isVideoPlaying = false;
        });
      }
    }
  }

  void _toggleVideoPlayback() {
    if (_videoController == null || !_videoController!.value.isInitialized) return;
    
    setState(() {
      if (_videoController!.value.isPlaying) {
        _videoController!.pause();
        _isVideoPlaying = false;
      } else {
        _videoController!.play();
        _isVideoPlaying = true;
      }
    });
  }

  Future<void> _toggleLike() async {
    if (_postId.isEmpty) return;
    
    // Optimistic update
    final previousLiked = _liked;
    final previousLikes = _likes;
    
    setState(() {
      _liked = !_liked;
      _likes = _liked ? _likes + 1 : (_likes > 0 ? _likes - 1 : 0);
    });
    
    try {
      await PostService().toggleLike(_postId);
      // Reload to get accurate count from server
      await _refreshPostData();
      if (mounted) setState(() {});
    } catch (e) {
      // Check if error is about notifications (database trigger issue)
      final errorStr = e.toString();
      if (errorStr.contains('actor_id') || errorStr.contains('notifications')) {
        // This is a database trigger error, but the like might have succeeded
        // Verify if like was actually created/deleted
        try {
          await _refreshPostData();
          if (mounted) setState(() {});
          // If refresh succeeded, the like worked, just ignore the notification error
          debugPrint('Like succeeded but notification trigger failed (ignored)');
          return;
        } catch (_) {
          // If refresh failed, revert
        }
      }
      
      // Revert on error
      if (mounted) {
        setState(() {
          _liked = previousLiked;
          _likes = previousLikes;
        });
      }
      debugPrint('Error toggling like: $e');
      // Don't show error snackbar for notification trigger errors
      if (!errorStr.contains('actor_id') && !errorStr.contains('notifications')) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Failed to like post')),
          );
        }
      }
    }
  }

  void _openComments() async {
    if (_postId.isEmpty) return;
    
    final result = await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => CommentBottomSheet(postId: _postId),
    );
    
    // Refresh comments count after closing
    if (mounted) {
      await _refreshPostData();
      setState(() {});
    }
  }

  void _openShareSheet() async {
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => SharePostSheet(post: widget.post),
    );
  }

  Future<void> _refreshPostData() async {
    if (_postId.isEmpty) return;
    
    try {
      // Fetch updated post data
      final posts = await PostService().fetchPosts();
      try {
        final updatedPost = posts.firstWhere((p) => p.id == _postId);
        _likes = updatedPost.likesCount;
        _comments = updatedPost.commentsCount;
        _liked = updatedPost.isLiked;
      } catch (_) {
        // Post not found in list, that's okay
        debugPrint('Post not found in refresh');
      }
    } catch (e) {
      debugPrint('Error refreshing post data: $e');
    }
  }

  bool _isTogglingFollow = false;

  Future<void> _toggleFollowAuthor() async {
    if (_authorId.isEmpty || _isTogglingFollow) return;
    final current = Supabase.instance.client.auth.currentUser?.id;
    if (current == null || current == _authorId) return;
    
    setState(() {
      _isTogglingFollow = true;
      _isFollowing = !_isFollowing; // Optimistic update
    });
    
    try {
      await ProfileService().toggleFollow(current, _authorId);
      final nowFollowing = await ProfileService().isFollowing(current, _authorId);
      if (mounted) {
        setState(() {
          _isFollowing = nowFollowing;
          _isTogglingFollow = false;
        });
      }
    } catch (e) {
      // Rollback on error
      if (mounted) {
        setState(() {
          _isFollowing = !_isFollowing;
          _isTogglingFollow = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to ${_isFollowing ? "follow" : "unfollow"}')),
        );
      }
    }
  }

  Widget _buildFollowButton() {
    return GestureDetector(
      onTap: _toggleFollowAuthor,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        decoration: BoxDecoration(
          color: _isFollowing ? Colors.white : ZunoColors.primary,
          border: Border.all(
            color: _isFollowing ? Colors.grey.shade300 : Colors.transparent,
            width: 1,
          ),
          borderRadius: BorderRadius.circular(20),
        ),
        child: _isTogglingFollow
            ? const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : Text(
                _isFollowing ? 'Following' : 'Follow',
                style: TextStyle(
                  color: _isFollowing ? Colors.black : Colors.white,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.post as dynamic;
    String imageUrl = '';
    String videoUrl = '';
    String caption = '';
    String username = '';

    String? userHandle;
    if (p is Map) {
      imageUrl = p['image_url'] ?? p['imageUrl'] ?? '';
      videoUrl = p['video_url'] ?? p['videoUrl'] ?? '';
      caption = p['caption'] ?? '';
      username = p['username'] ?? '';
      userHandle = p['handle'] ?? p['user_handle'];
    } else {
      // PostModel object
      imageUrl = p.imageUrl ?? '';
      videoUrl = p.videoUrl ?? '';
      caption = p.caption ?? '';
      username = p.username ?? '';
      userHandle = p.handle;
    }

    // Re-initialize video if URL changed
    if (videoUrl.isNotEmpty && videoUrl.trim().isNotEmpty) {
      final currentVideoUrl = _videoController?.dataSource ?? '';
      if (currentVideoUrl != videoUrl) {
        // Dispose old controller
        _videoController?.dispose();
        _videoController = null;
        _isVideoPlaying = false;
        
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && videoUrl.isNotEmpty) {
            _initializeVideo(videoUrl);
          }
        });
      }
    } else {
      // Dispose video controller if no video
      if (_videoController != null) {
        _videoController?.dispose();
        _videoController = null;
        _isVideoPlaying = false;
      }
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 20,
            offset: const Offset(0, 4),
            spreadRadius: 0,
          ),
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 6,
            offset: const Offset(0, 2),
            spreadRadius: 0,
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header with username - Modern design
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children: [
                // Clickable avatar to navigate to profile
                GestureDetector(
                  onTap: _authorId.isNotEmpty
                      ? () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => ProfileScreen(
                                userId: _authorId,
                                initialProfile: ProfileData(
                                  userId: _authorId,
                                  username: username,
                                  handle: userHandle ?? '',
                                  bio: '', city: '', college: '', 
                                  avatarUrl: '', // Avatar might be separate or not easily accessible here without more changes
                                  followersCount: 0, followingCount: 0,
                                ),
                              ),
                            ),
                          );
                        }
                      : null,
                  child: Container(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        colors: [Colors.orange.shade300, Colors.pink.shade300],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.orange.withValues(alpha: 0.3),
                          blurRadius: 8,
                          spreadRadius: 0,
                        ),
                      ],
                    ),
                    padding: const EdgeInsets.all(2),
                    child: const CircleAvatar(
                      radius: 18,
                      backgroundColor: Colors.white,
                      child: CircleAvatar(
                        radius: 16,
                        backgroundColor: Colors.grey,
                        child: Icon(Icons.person, size: 18, color: Colors.white),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Clickable username to navigate to profile
                      GestureDetector(
                        onTap: _authorId.isNotEmpty
                            ? () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => ProfileScreen(
                                      userId: _authorId,
                                      initialProfile: ProfileData(
                                        userId: _authorId,
                                        username: username,
                                        handle: userHandle ?? '',
                                        bio: '', city: '', college: '', 
                                        avatarUrl: '',
                                        followersCount: 0, followingCount: 0,
                                      ),
                                    ),
                                  ),
                                );
                              }
                            : null,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              username.isNotEmpty ? username : 'User',
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 15,
                                letterSpacing: -0.3,
                              ),
                            ),
                            if (userHandle != null && userHandle.isNotEmpty) ...[
                              const SizedBox(height: 2),
                              Text(
                                userHandle,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Colors.grey.shade600,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      if (videoUrl.isNotEmpty)
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: Colors.red.shade50,
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                'REEL',
                                style: TextStyle(
                                  color: Colors.red.shade700,
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: 0.5,
                                ),
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
                // Follow button (only show if not owner and author ID is available)
                if (!_isOwner && _authorId.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: _buildFollowButton(),
                  ),
                IconButton(
                  icon: const Icon(Icons.more_vert, size: 20),
                  onPressed: () {},
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                ),
              ],
            ),
          ),
          
          // Post Media (Image or Video) - Enhanced with border
          Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(0),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.1),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(0),
              child: AspectRatio(
                aspectRatio: 1.0,
                child: videoUrl.isNotEmpty
                    ? _buildVideoPlayer()
                    : imageUrl.isNotEmpty
                        ? Stack(
                            fit: StackFit.expand,
                            children: [
                              Image.network(
                                imageUrl,
                                fit: BoxFit.cover,
                                width: double.infinity,
                                loadingBuilder: (context, child, loadingProgress) {
                                  if (loadingProgress == null) return child;
                                  return Container(
                                    decoration: BoxDecoration(
                                      gradient: LinearGradient(
                                        colors: [
                                          Colors.grey.shade200,
                                          Colors.grey.shade300,
                                        ],
                                        begin: Alignment.topLeft,
                                        end: Alignment.bottomRight,
                                      ),
                                    ),
                                    child: Center(
                                      child: CircularProgressIndicator(
                                        value: loadingProgress.expectedTotalBytes != null
                                            ? loadingProgress.cumulativeBytesLoaded /
                                                loadingProgress.expectedTotalBytes!
                                            : null,
                                        strokeWidth: 3,
                                        color: Colors.orange,
                                      ),
                                    ),
                                  );
                                },
                                errorBuilder: (context, error, stackTrace) => Container(
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      colors: [
                                        Colors.grey.shade200,
                                        Colors.grey.shade300,
                                      ],
                                    ),
                                  ),
                                  child: const Icon(Icons.broken_image, size: 50, color: Colors.grey),
                                ),
                              ),
                            ],
                          )
                        : Container(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: [
                                  Colors.grey.shade200,
                                  Colors.grey.shade300,
                                ],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                            ),
                            child: const Icon(Icons.image, size: 50, color: Colors.grey),
                          ),
              ),
            ),
          ),
          
          // Action buttons - Modern design with better spacing
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              children: [
                _buildActionButton(
                  icon: _liked ? Icons.favorite : Icons.favorite_border,
                  color: _liked ? Colors.red : Colors.black87,
                  onTap: _toggleLike,
                  size: 26,
                ),
                const SizedBox(width: 16),
                _buildActionButton(
                  icon: Icons.chat_bubble_outline,
                  color: Colors.black87,
                  onTap: _openComments,
                  size: 26,
                ),
                const SizedBox(width: 16),
                _buildActionButton(
                  icon: Icons.send_outlined,
                  color: Colors.black87,
                  onTap: _openShareSheet,
                  size: 26,
                ),
                const Spacer(),
                _buildActionButton(
                  icon: _saved ? Icons.bookmark : Icons.bookmark_border,
                  color: _saved ? Colors.blue : Colors.black87,
                  onTap: _toggleSave,
                  size: 26,
                ),
              ],
            ),
          ),
          
          // Likes count - Modern styling
          if (_likes > 0 || _liked)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  Container(
                    width: 20,
                    height: 20,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        colors: [Colors.red.shade400, Colors.pink.shade400],
                      ),
                    ),
                    child: const Icon(Icons.favorite, size: 12, color: Colors.white),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    '$_likes ${_likes == 1 ? 'like' : 'likes'}',
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 14,
                      letterSpacing: -0.2,
                    ),
                  ),
                ],
              ),
            ),
          
          // Caption with username - Enhanced typography
          if (caption.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
              child: RichText(
                text: TextSpan(
                  style: const TextStyle(
                    color: Colors.black87,
                    fontSize: 14,
                    height: 1.4,
                  ),
                  children: [
                    TextSpan(
                      text: '$username ',
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        letterSpacing: -0.2,
                      ),
                    ),
                    TextSpan(
                      text: caption,
                      style: const TextStyle(
                        fontWeight: FontWeight.normal,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          
          // Comments count - Modern link style
          if (_comments > 0)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
              child: GestureDetector(
                onTap: _openComments,
                child: Text(
                  'View all $_comments ${_comments == 1 ? 'comment' : 'comments'}',
                  style: TextStyle(
                    color: Colors.grey.shade600,
                    fontSize: 14,
                    fontWeight: FontWeight.w400,
                  ),
                ),
              ),
            ),
          
          if (_comments == 0 && caption.isEmpty) const SizedBox(height: 4),
        ],
      ),
    );
  }

  Widget _buildActionButton({
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
    required double size,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.all(8),
          child: Icon(
            icon,
            color: color,
            size: size,
          ),
        ),
      ),
    );
  }

  Widget _buildVideoPlayer() {
    if (_videoController == null) {
      return Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [Colors.black, Colors.grey.shade900],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: const Center(
          child: CircularProgressIndicator(
            color: Colors.white,
            strokeWidth: 3,
          ),
        ),
      );
    }

    if (!_videoController!.value.isInitialized) {
      return Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [Colors.black, Colors.grey.shade900],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: const Center(
          child: CircularProgressIndicator(
            color: Colors.white,
            strokeWidth: 3,
          ),
        ),
      );
    }

    return GestureDetector(
      onTap: _toggleVideoPlayback,
      child: Stack(
        alignment: Alignment.center,
        fit: StackFit.expand,
        children: [
          AspectRatio(
            aspectRatio: _videoController!.value.aspectRatio,
            child: VideoPlayer(_videoController!),
          ),
          // Play/Pause overlay - Modern design
          if (!_isVideoPlaying || !_videoController!.value.isPlaying)
            Container(
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.4),
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.3),
                    blurRadius: 12,
                    spreadRadius: 2,
                  ),
                ],
              ),
              padding: const EdgeInsets.all(12),
              child: const Icon(
                Icons.play_arrow,
                color: Colors.white,
                size: 56,
              ),
            ),
          // Video indicator - Modern badge
          Positioned(
            top: 12,
            right: 12,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.7),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.3),
                  width: 1,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.3),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.play_circle_filled, color: Colors.white, size: 14),
                  SizedBox(width: 4),
                  Text(
                    'REEL',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.5,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
