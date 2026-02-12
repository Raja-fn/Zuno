import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:zuno/models/profile_data.dart';
import 'package:zuno/services/profile_service.dart';
import 'package:zuno/features/profile/profile_screen.dart';
import 'package:zuno/core/design/zuno_colors.dart';

class FollowListScreen extends StatefulWidget {
  final String userId;
  final String mode; // 'followers' or 'following'
  const FollowListScreen({Key? key, required this.userId, required this.mode}) : super(key: key);

  @override
  State<FollowListScreen> createState() => _FollowListScreenState();
}

class _FollowListScreenState extends State<FollowListScreen> {
  bool _loading = true;
  List<ProfileData> _people = [];
  String? _currentUserId = Supabase.instance.client.auth.currentUser?.id;
  final Map<String, bool> _followingStatus = {};
  final Map<String, bool> _togglingStatus = {};

  @override
  void initState() {
    super.initState();
    _loadList();
  }

  Future<void> _loadList() async {
    setState(() => _loading = true);
    final userId = widget.userId;
    List<String> ids = [];
    final sup = Supabase.instance.client;
    if (widget.mode == 'followers') {
      final res = await sup.from('follows').select('follower_id').eq('following_id', userId);
      ids = (res as List).map((m) => m['follower_id'] as String).toList();
    } else {
      final res = await sup.from('follows').select('following_id').eq('follower_id', userId);
      ids = (res as List).map((m) => m['following_id'] as String).toList();
    }
    if (ids.isEmpty) {
      setState(() {
        _loading = false;
        _people = [];
      });
      return;
    }
    List<ProfileData> list = [];
    final service = ProfileService();
    for (final id in ids) {
      final p = await sup
          .from('profiles')
          .select('id, username, handle, avatar_url, bio, city, college, followers_count, following_count')
          .eq('id', id)
          .maybeSingle();
      if (p != null) {
        list.add(ProfileData.fromMap(p as Map<String, dynamic>));
        // Check following status
        if (_currentUserId != null && _currentUserId != id) {
          final isFollowing = await service.isFollowing(_currentUserId!, id);
          _followingStatus[id] = isFollowing;
        }
      }
    }
    setState(() {
      _people = list;
      _loading = false;
    });
  }

  Future<void> _toggleFollow(String targetUserId) async {
    if (_currentUserId == null || _currentUserId == targetUserId || _togglingStatus[targetUserId] == true) return;

    setState(() {
      _togglingStatus[targetUserId] = true;
      _followingStatus[targetUserId] = !(_followingStatus[targetUserId] ?? false);
    });

    try {
      await ProfileService().toggleFollow(_currentUserId!, targetUserId);
    } catch (e) {
      // Rollback on error
      setState(() {
        _followingStatus[targetUserId] = !(_followingStatus[targetUserId] ?? false);
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to ${_followingStatus[targetUserId]! ? "follow" : "unfollow"}')),
        );
      }
    } finally {
      setState(() {
        _togglingStatus[targetUserId] = false;
      });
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
          widget.mode == 'followers' ? 'Followers' : 'Following',
          style: const TextStyle(
            color: Colors.black,
            fontSize: 20,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _people.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        widget.mode == 'followers' ? Icons.people_outline : Icons.person_outline,
                        size: 64,
                        color: Colors.grey.shade300,
                      ),
                      const SizedBox(height: 16),
                      Text(
                        widget.mode == 'followers' ? 'No followers yet' : 'Not following anyone yet',
                        style: TextStyle(
                          fontSize: 16,
                          color: Colors.grey.shade600,
                        ),
                      ),
                    ],
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _loadList,
                  child: ListView.builder(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    itemCount: _people.length,
                    itemBuilder: (ctx, i) {
                      final p = _people[i];
                      final isMe = _currentUserId != null && _currentUserId == p.userId;
                      final isFollowing = _followingStatus[p.userId] ?? false;
                      final isToggling = _togglingStatus[p.userId] ?? false;

                      return InkWell(
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => ProfileScreen(
                                userId: p.userId,
                                initialProfile: p, // Pass existing data
                              ),
                            ),
                          );
                        },
                        child: Container(
                          margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: Colors.grey.shade200),
                          ),
                          child: Row(
                            children: [
                              CircleAvatar(
                                radius: 28,
                                backgroundColor: Colors.grey.shade200,
                                backgroundImage: p.avatarUrl.isNotEmpty ? NetworkImage(p.avatarUrl) : null,
                                child: p.avatarUrl.isEmpty
                                    ? const Icon(Icons.person, color: Colors.grey)
                                    : null,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      p.username,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                        fontSize: 15,
                                      ),
                                    ),
                                    if (p.handle.isNotEmpty) ...[
                                      const SizedBox(height: 2),
                                      Text(
                                        p.handle,
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: Colors.grey.shade600,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ],
                                    if (p.bio.isNotEmpty) ...[
                                      const SizedBox(height: 2),
                                      Text(
                                        p.bio,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 13,
                                          color: Colors.grey.shade600,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                              if (!isMe)
                                SizedBox(
                                  width: 100,
                                  child: ElevatedButton(
                                    onPressed: isToggling ? null : () => _toggleFollow(p.userId),
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: isFollowing ? Colors.white : ZunoColors.primary,
                                      foregroundColor: isFollowing ? Colors.black : Colors.white,
                                      elevation: 0,
                                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(8),
                                        side: BorderSide(
                                          color: isFollowing ? Colors.grey.shade300 : Colors.transparent,
                                        ),
                                      ),
                                    ),
                                    child: isToggling
                                        ? const SizedBox(
                                            width: 16,
                                            height: 16,
                                            child: CircularProgressIndicator(strokeWidth: 2),
                                          )
                                        : Text(
                                            isFollowing ? 'Following' : 'Follow',
                                            style: const TextStyle(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
    );
  }
}
