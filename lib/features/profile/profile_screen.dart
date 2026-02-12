import 'dart:async';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:zuno/models/profile_data.dart';
import 'package:zuno/services/profile_service.dart';
import 'edit_profile_screen.dart';
import 'follow_list_screen.dart';
import 'package:zuno/services/post_service.dart';
import 'package:zuno/features/feed/models/post_model.dart';
import 'package:zuno/features/profile/activity_screen.dart';
import 'package:zuno/features/profile/archive_screen.dart';
import 'package:zuno/features/auth/login_screen.dart';
import 'package:zuno/core/design/zuno_colors.dart';
import 'package:zuno/services/chat_service.dart';
import 'package:zuno/features/chat/chat_screen.dart';

class ProfileScreen extends StatefulWidget {
  final String userId;
  final ProfileData? initialProfile; // New optional parameter

  const ProfileScreen({
    Key? key, 
    required this.userId, 
    this.initialProfile,
  }) : super(key: key);

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen>
    with SingleTickerProviderStateMixin {
  final _service = ProfileService();
  final _postService = PostService();
  ProfileData? _profile;
  List<PostModel> _posts = [];
  List<PostModel> _reels = [];
  bool _loadingProfile = true;
  bool _loadingPosts = true;
  bool _isFollowing = false;
  bool _isTogglingFollow = false;
  late TabController _tabController;
  StreamSubscription<ProfileData?>? _profileSubscription;

  String? get _currentUserId => Supabase.instance.client.auth.currentUser?.id;

  bool get _isOwnProfile => _currentUserId != null && _currentUserId == widget.userId;

  @override
  void initState() {
    super.initState();
    _profile = widget.initialProfile;
    // If we have initial data, we aren't "loading" drastically, but we still fetch fresh data
    _loadingProfile = widget.initialProfile == null;
    
    _tabController = TabController(length: 2, vsync: this);
    _loadProfile();
    _loadPosts();
    _checkFollowingStatus();
    _subscribeToProfile();
  }

  void _subscribeToProfile() {
    _profileSubscription?.cancel();
    _profileSubscription = _service.streamProfile(widget.userId).listen((profile) {
      if (mounted && profile != null) {
        setState(() {
          _profile = profile;
          _loadingProfile = false;
        });
      }
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    _profileSubscription?.cancel();
    super.dispose();
  }

  Future<void> _loadProfile() async {
    // Only show loading indicator if we don't have profile data yet
    if (_profile == null) {
      setState(() => _loadingProfile = true);
    }
    
    try {
      final profile = await _service.fetchProfile(widget.userId);
      if (!mounted) return;
      setState(() {
        // Only update if we got a valid profile, or if we had nothing before
        if (profile != null) {
          _profile = profile;
        } else if (_profile == null) {
          // If fetch returned null (e.g. strict RLS) and we have no initial profile,
          // create a placeholder to avoid "Profile not found" error screen for valid user IDs.
          _profile = ProfileData(
            userId: widget.userId,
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
        _loadingProfile = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadingProfile = false;
      });
      debugPrint('Error loading profile: $e');
    }
  }

  Future<void> _loadPosts() async {
    setState(() => _loadingPosts = true);
    final posts = await _postService.fetchPostsByUser(widget.userId);
    if (!mounted) return;
    setState(() {
      _posts = posts;
      _reels = posts.where((p) => p.videoUrl != null && p.videoUrl!.isNotEmpty).toList();
      _loadingPosts = false;
    });
  }

  Future<void> _checkFollowingStatus() async {
    if (_isOwnProfile || _currentUserId == null) return;
    final isFollowing = await _service.isFollowing(_currentUserId!, widget.userId);
    if (!mounted) return;
    setState(() {
      _isFollowing = isFollowing;
    });
  }

  Future<void> _changeAvatar() async {
    if (!_isOwnProfile) return;
    final file = await _service.pickAvatarImage();
    if (file == null) return;
    await _service.uploadAvatar(file, widget.userId);
    await _loadProfile();
  }

  Future<void> _toggleFollow() async {
    if (_currentUserId == null || _currentUserId == widget.userId || _isTogglingFollow) return;
    
    setState(() {
      _isTogglingFollow = true;
      _isFollowing = !_isFollowing; // Optimistic update
    });

    try {
      await _service.toggleFollow(_currentUserId!, widget.userId);
      await _loadProfile(); // Refresh to get updated counts
    } catch (e) {
      // Rollback on error
      if (mounted) {
        setState(() {
          _isFollowing = !_isFollowing;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to ${_isFollowing ? "follow" : "unfollow"}')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isTogglingFollow = false);
      }
    }
  }

  Future<void> _startChat(String otherUserId) async {
    final currentUserId = _currentUserId;
    if (currentUserId == null) return;

    try {
      final chatId = await ChatService().getOrCreateChat(
        currentUserId: currentUserId,
        otherUserId: otherUserId,
      );

      if (!mounted) return;

      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ChatScreen(
            chatId: chatId,
            otherUserId: otherUserId,
          ),
        ),
      );
    } catch (e) {
      debugPrint('Error starting chat: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Failed to start chat')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        title: Text(
          _profile?.username ?? 'Profile',
          style: const TextStyle(
            color: Colors.black,
            fontSize: 20,
            fontWeight: FontWeight.bold,
          ),
        ),
        actions: [
          if (_isOwnProfile)
            IconButton(
              icon: const Icon(Icons.settings, color: Colors.black),
              onPressed: () {
                showModalBottomSheet(
                  context: context,
                  shape: const RoundedRectangleBorder(
                    borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
                  ),
                  builder: (context) => Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 40,
                        height: 5,
                        margin: const EdgeInsets.symmetric(vertical: 8),
                        decoration: BoxDecoration(
                          color: Colors.grey[300],
                          borderRadius: BorderRadius.circular(2.5),
                        ),
                      ),
                      // Removed "Settings" tile as requested
                      ListTile(
                        leading: const Icon(Icons.archive_outlined),
                        title: const Text('Archive'),
                        onTap: () {
                          Navigator.pop(context);
                          Navigator.push(context, MaterialPageRoute(builder: (_) => const ArchiveScreen()));
                        },
                      ),
                      ListTile(
                        leading: const Icon(Icons.history),
                        title: const Text('Your Activity'),
                        onTap: () {
                          Navigator.pop(context);
                          Navigator.push(context, MaterialPageRoute(builder: (_) => const ActivityScreen()));
                        },
                      ),
                      ListTile(
                        leading: const Icon(Icons.qr_code),
                        title: const Text('QR Code'),
                        onTap: () {
                          Navigator.pop(context);
                          // QR Code Action
                        },
                      ),
                      const Divider(),
                      ListTile(
                        leading: const Icon(Icons.logout, color: Colors.red),
                        title: const Text('Logout', style: TextStyle(color: Colors.red)),
                        onTap: () async {
                          Navigator.pop(context);
                          try {
                            await Supabase.instance.client.auth.signOut();
                            if (mounted) {
                              Navigator.of(context).pushAndRemoveUntil(
                                MaterialPageRoute(builder: (_) => const LoginScreen()),
                                (route) => false,
                              );
                            }
                          } catch (e) {
                             debugPrint("Logout error: $e");
                          }
                        },
                      ),
                      const SizedBox(height: 20),
                    ],
                  ),
                );
              },
            ),
        ],
      ),
      body: _loadingProfile
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: () async {
                await _loadProfile();
                await _loadPosts();
                await _checkFollowingStatus();
              },
              child: _buildProfileUI(_profile),
            ),
    );
  }

  Widget _buildProfileUI(ProfileData? profile) {
    if (profile == null) {
      return SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        child: SizedBox(
          height: MediaQuery.of(context).size.height - 200,
          child: Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.person_off, size: 64, color: Colors.grey.shade300),
                const SizedBox(height: 16),
                Text(
                  'Profile not found',
                  style: TextStyle(
                    fontSize: 16,
                    color: Colors.grey.shade600,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 8),
                TextButton(
                  onPressed: () {
                    _loadProfile();
                    _loadPosts();
                  },
                  child: const Text('Retry'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final postsCount = _posts.length;
    final followers = profile.followersCount;
    final following = profile.followingCount;

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Profile Header
          Padding(
            padding: const EdgeInsets.all(20.0),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Avatar
                GestureDetector(
                  onTap: _isOwnProfile ? _changeAvatar : null,
                  child: Stack(
                    children: [
                      Container(
                        width: 90,
                        height: 90,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: LinearGradient(
                            colors: [ZunoColors.primary, ZunoColors.secondary],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: ZunoColors.primary.withValues(alpha: 0.3),
                              blurRadius: 15,
                              spreadRadius: 2,
                            ),
                          ],
                        ),
                        padding: const EdgeInsets.all(3),
                        child: CircleAvatar(
                          radius: 42,
                          backgroundColor: Colors.white,
                          child: CircleAvatar(
                            radius: 40,
                            backgroundImage: profile.avatarUrl.isNotEmpty
                                ? NetworkImage(profile.avatarUrl)
                                : null,
                            child: profile.avatarUrl.isEmpty
                                ? const Icon(Icons.person, size: 40, color: Colors.grey)
                                : null,
                          ),
                        ),
                      ),
                      if (_isOwnProfile)
                        Positioned(
                          bottom: 0,
                          right: 0,
                          child: Container(
                            padding: const EdgeInsets.all(6),
                            decoration: BoxDecoration(
                              color: ZunoColors.primary,
                              shape: BoxShape.circle,
                              border: Border.all(color: Colors.white, width: 2),
                            ),
                            child: const Icon(
                              Icons.camera_alt,
                              size: 16,
                              color: Colors.white,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 20),
                // Stats
                Expanded(
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceAround,
                        children: [
                          _StatTile(
                            label: 'Posts',
                            value: postsCount.toString(),
                            onTap: null,
                          ),
                          _StatTile(
                            label: 'Followers',
                            value: followers.toString(),
                            onTap: () => Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => FollowListScreen(
                                      userId: profile.userId,
                                      mode: 'followers',
                                    ),
                                  ),
                                ).then((_) => _loadProfile()),
                          ),
                          _StatTile(
                            label: 'Following',
                            value: following.toString(),
                            onTap: () => Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => FollowListScreen(
                                      userId: profile.userId,
                                      mode: 'following',
                                    ),
                                  ),
                                ).then((_) => _loadProfile()),
                          ),
                        ],
                      ),
                const SizedBox(height: 16),
                // Action Buttons
                _isOwnProfile
                    ? Row(
                        children: [
                          Expanded(
                            child: _ActionButton(
                              label: 'Edit Profile',
                              onPressed: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => EditProfileScreen(profile: profile),
                                  ),
                                ).then((_) {
                                  _loadProfile();
                                  _loadPosts();
                                });
                              },
                              isPrimary: true,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              border: Border.all(color: Colors.grey.shade300),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Icon(Icons.share, color: Colors.black),
                          ),
                        ],
                      )
                    : Row(
                        children: [
                          Expanded(
                            child: _ActionButton(
                              label: _isFollowing ? 'Following' : 'Follow',
                              onPressed: _isTogglingFollow ? null : _toggleFollow,
                              isPrimary: !_isFollowing,
                              isLoading: _isTogglingFollow,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _ActionButton(
                              label: 'Message',
                              onPressed: () => _startChat(profile.userId),
                            ),
                          ),
                        ],
                      ),
              ],
            ),
          ),
              ],
            ),
          ),
          // Username and Bio
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                      Text(
                        profile.username,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      if (profile.handle.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          profile.handle,
                          style: TextStyle(
                            fontSize: 14,
                            color: Colors.grey.shade600,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                if (profile.bio.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    profile.bio,
                    style: TextStyle(
                      fontSize: 14,
                      color: Colors.grey.shade700,
                    ),
                  ),
                ],
                if (profile.city.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Icon(Icons.location_on, size: 14, color: Colors.grey.shade600),
                      const SizedBox(width: 4),
                      Text(
                        profile.city,
                        style: TextStyle(
                          fontSize: 13,
                          color: Colors.grey.shade600,
                        ),
                      ),
                    ],
                  ),
                ],
                if (profile.college.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Icon(Icons.school, size: 14, color: Colors.grey.shade600),
                      const SizedBox(width: 4),
                      Text(
                        profile.college,
                        style: TextStyle(
                          fontSize: 13,
                          color: Colors.grey.shade600,
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 24),
          // Tab Bar
          TabBar(
            controller: _tabController,
            indicatorColor: ZunoColors.primary,
            labelColor: Colors.black,
            unselectedLabelColor: Colors.grey,
            tabs: const [
              Tab(
                icon: Icon(Icons.grid_on),
                text: 'Posts',
              ),
              Tab(
                icon: Icon(Icons.video_library),
                text: 'Reels',
              ),
            ],
          ),
          // Posts/Reels Grid
          SizedBox(
            height: MediaQuery.of(context).size.height * 0.5,
            child: TabBarView(
              controller: _tabController,
              children: [
                _buildPostsGrid(_posts, isLoading: _loadingPosts),
                _buildPostsGrid(_reels, isLoading: _loadingPosts),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPostsGrid(List<PostModel> posts, {bool isLoading = false}) {
    if (isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (posts.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.photo_library_outlined, size: 64, color: Colors.grey.shade300),
            const SizedBox(height: 16),
            Text(
              'No posts yet',
              style: TextStyle(
                fontSize: 16,
                color: Colors.grey.shade600,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      );
    }
    return GridView.builder(
      padding: const EdgeInsets.all(2),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        crossAxisSpacing: 2,
        mainAxisSpacing: 2,
        childAspectRatio: 1,
      ),
      itemCount: posts.length,
      itemBuilder: (context, index) {
        final post = posts[index];
        final hasVideo = post.videoUrl != null && post.videoUrl!.isNotEmpty;
        final hasImage = post.imageUrl != null && post.imageUrl!.isNotEmpty;
        
        return GestureDetector(
          onTap: () {
            // Can navigate to post detail screen later
          },
          child: Stack(
            fit: StackFit.expand,
            children: [
              hasVideo
                  ? Container(
                      color: Colors.black,
                      child: const Center(
                        child: Icon(
                          Icons.play_circle_outline,
                          color: Colors.white,
                          size: 32,
                        ),
                      ),
                    )
                  : hasImage
                      ? Image.network(
                          post.imageUrl!,
                          fit: BoxFit.cover,
                          errorBuilder: (context, error, stackTrace) {
                            return Container(
                              color: Colors.grey.shade200,
                              child: const Icon(Icons.broken_image, color: Colors.grey),
                            );
                          },
                        )
                      : Container(
                          color: Colors.grey.shade200,
                          child: const Icon(Icons.image, color: Colors.grey),
                        ),
              if (hasVideo)
                Positioned(
                  top: 8,
                  right: 8,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.6),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.play_arrow, color: Colors.white, size: 12),
                        SizedBox(width: 2),
                        Text(
                          'REEL',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _StatTile extends StatelessWidget {
  final String label;
  final String value;
  final VoidCallback? onTap;
  const _StatTile({
    required this.label,
    required this.value,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    Widget content = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          value,
          style: const TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 18,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: TextStyle(
            fontSize: 13,
            color: Colors.grey.shade600,
          ),
        ),
      ],
    );

    if (onTap != null) {
      return GestureDetector(
        onTap: onTap,
        child: content,
      );
    }
    return content;
  }
}

class _ActionButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final bool isPrimary;
  final bool isLoading;

  const _ActionButton({
    required this.label,
    this.onPressed,
    this.isPrimary = false,
    this.isLoading = false,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton(
        onPressed: isLoading ? null : onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: isPrimary ? ZunoColors.primary : Colors.white,
          foregroundColor: isPrimary ? Colors.white : Colors.black,
          elevation: 0,
          padding: const EdgeInsets.symmetric(vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
            side: BorderSide(
              color: isPrimary ? Colors.transparent : Colors.grey.shade300,
            ),
          ),
        ),
        child: isLoading
            ? const SizedBox(
                height: 16,
                width: 16,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : Text(
                label,
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 14,
                ),
              ),
      ),
    );
  }
}

