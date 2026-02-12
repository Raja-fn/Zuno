import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:zuno/services/notification_service.dart';
import 'package:zuno/services/profile_service.dart';
import 'package:zuno/services/chat_service.dart';
import 'package:zuno/features/chat/chat_screen.dart';
import 'package:zuno/features/profile/profile_screen.dart';
import 'package:zuno/models/profile_data.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  final _service = NotificationService();
  final _supabase = Supabase.instance.client;
  
  // Track follow states for each user
  final Map<String, bool> _followStates = {};
  final Map<String, bool> _followingLoading = {};

  @override
  void initState() {
    super.initState();
  }

  Future<void> _checkFollowStatus(String userId) async {
    if (_followStates.containsKey(userId)) return;
    
    final currentUserId = _supabase.auth.currentUser?.id;
    if (currentUserId == null) return;
    
    try {
      final isFollowing = await ProfileService().isFollowing(currentUserId, userId);
      if (mounted) {
        setState(() {
          _followStates[userId] = isFollowing;
        });
      }
    } catch (e) {
      debugPrint('Error checking follow status: $e');
    }
  }

  Future<void> _toggleFollow(String userId) async {
    final currentUserId = _supabase.auth.currentUser?.id;
    if (currentUserId == null) return;
    
    setState(() {
      _followingLoading[userId] = true;
    });
    
    try {
      await ProfileService().toggleFollow(currentUserId, userId);
      final newStatus = await ProfileService().isFollowing(currentUserId, userId);
      
      if (mounted) {
        setState(() {
          _followStates[userId] = newStatus;
          _followingLoading[userId] = false;
        });
      }
    } catch (e) {
      debugPrint('Error toggling follow: $e');
      if (mounted) {
        setState(() {
          _followingLoading[userId] = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to follow user')),
        );
      }
    }
  }

  IconData _iconForType(String type) {
    switch (type) {
      case 'like':
        return Icons.favorite;
      case 'follow':
        return Icons.person_add;
      case 'comment':
        return Icons.chat_bubble;
      case 'message':
        return Icons.chat;
      default:
        return Icons.notifications;
    }
  }

  Color _colorForType(String type) {
    switch (type) {
      case 'like':
        return Colors.red;
      case 'follow':
        return Colors.blue;
      case 'comment':
        return Colors.green;
      case 'message':
        return Colors.purple;
      default:
        return Colors.grey;
    }
  }

  String _messageForType(String type, String actor) {
    switch (type) {
      case 'like':
        return "liked your post";
      case 'follow':
        return "started following you";
      case 'comment':
        return "commented on your post";
      case 'message':
        return "sent you a message";
      default:
        return "sent you a notification";
    }
  }

  Widget _buildFollowButton(String userId) {
    final isFollowing = _followStates[userId] ?? false;
    final isLoading = _followingLoading[userId] ?? false;
    
    return GestureDetector(
      onTap: isLoading ? null : () => _toggleFollow(userId),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
        decoration: BoxDecoration(
          color: isFollowing ? Colors.grey.shade200 : Colors.blue,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isFollowing ? Colors.grey.shade300 : Colors.blue,
          ),
        ),
        child: isLoading
            ? const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
              )
            : Text(
                isFollowing ? 'Following' : 'Follow Back',
                style: TextStyle(
                  color: isFollowing ? Colors.black87 : Colors.white,
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
              ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF9F9F9),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        title: const Text(
          "Notifications",
          style: TextStyle(
            color: Colors.black,
            fontSize: 22,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      body: StreamBuilder<List<Map<String, dynamic>>>(
        stream: _service.streamNotifications(),
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snap.hasError) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text('Error: ${snap.error.toString()}'),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: () => setState(() {}),
                    child: const Text('Retry'),
                  ),
                ],
              ),
            );
          }

          final notifications = snap.data ?? [];

          if (notifications.isEmpty) {
            return const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.notifications_none, size: 64, color: Colors.grey),
                  SizedBox(height: 16),
                  Text(
                    "No notifications yet",
                    style: TextStyle(color: Colors.grey, fontSize: 16),
                  ),
                ],
              ),
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: notifications.length,
            itemBuilder: (context, index) {
              final n = notifications[index];
              final type = n['type'] ?? 'notification';

              // Get actor data
              String actorName = 'Someone';
              String? actorHandle;
              String? actorAvatar;
              String? actorId;

              if (n['actor'] != null && n['actor'] is Map) {
                actorName = n['actor']['username'] ?? 'Someone';
                actorHandle = n['actor']['handle'];
                actorAvatar = n['actor']['avatar_url'];
                actorId = n['actor']['id'] ?? n['actor_id'];
              } else {
                actorId = n['actor_id'] ?? n['user_id'] ?? n['from_user_id'] ?? n['sender_id'];
              }

              // Check follow status for follow notifications
              if (type == 'follow' && actorId != null) {
                _checkFollowStatus(actorId);
              }

              return GestureDetector(
                onTap: () async {
                  await _service.markAsRead(n['id']);

                  // Navigate based on type
                  if (type == 'message' && actorId != null) {
                    final currentUserId = _supabase.auth.currentUser?.id;
                    if (currentUserId != null) {
                      final chatId = await ChatService().getOrCreateChat(
                        otherUserId: actorId!,
                        currentUserId: currentUserId,
                      );

                      if (!mounted) return;

                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => ChatScreen(
                            chatId: chatId,
                            otherUserId: actorId!,
                          ),
                        ),
                      );
                    }
                  } else if (actorId != null && (type == 'follow' || type == 'like' || type == 'comment')) {
                    // Create minimal profile data from notification if available
                    ProfileData? initialProfile;
                    if (n['actor'] != null && n['actor'] is Map) {
                      try {
                        final actorMap = n['actor'] as Map<String, dynamic>;
                        // Ensure ID is present
                        actorMap['id'] = actorMap['id'] ?? actorId;
                        initialProfile = ProfileData.fromMap(actorMap);
                      } catch (_) {}
                    }
                    
                    // Navigate to user profile
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => ProfileScreen(
                          userId: actorId!,
                          initialProfile: initialProfile,
                        ),
                      ),
                    );
                  }
                },
                child: Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: n['is_read'] ? Colors.white : Colors.blue.shade50,
                    borderRadius: BorderRadius.circular(12),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.05),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      // Avatar with notification icon badge
                      Stack(
                        children: [
                          CircleAvatar(
                            radius: 24,
                            backgroundImage: actorAvatar != null
                                ? NetworkImage(actorAvatar)
                                : null,
                            backgroundColor: Colors.grey.shade300,
                            child: actorAvatar == null
                                ? const Icon(Icons.person, color: Colors.white)
                                : null,
                          ),
                          Positioned(
                            right: 0,
                            bottom: 0,
                            child: Container(
                              padding: const EdgeInsets.all(4),
                              decoration: BoxDecoration(
                                color: _colorForType(type),
                                shape: BoxShape.circle,
                                border: Border.all(color: Colors.white, width: 2),
                              ),
                              child: Icon(
                                _iconForType(type),
                                size: 12,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(width: 12),
                      
                      // Content
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            RichText(
                              text: TextSpan(
                                style: const TextStyle(
                                  color: Colors.black87,
                                  fontSize: 14,
                                ),
                                children: [
                                  TextSpan(
                                    text: actorName,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  TextSpan(
                                    text: ' ${_messageForType(type, actorName)}',
                                  ),
                                ],
                              ),
                            ),
                            if (actorHandle != null) ...[
                              const SizedBox(height: 2),
                              Text(
                                actorHandle,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Colors.grey.shade600,
                                ),
                              ),
                            ],
                            const SizedBox(height: 4),
                            Text(
                              _timeAgo(n['created_at']),
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.grey.shade500,
                              ),
                            ),
                          ],
                        ),
                      ),
                      
                      // Action button (for follow notifications)
                      if (type == 'follow' && actorId != null)
                        _buildFollowButton(actorId),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }

  String _timeAgo(String iso) {
    final time = DateTime.parse(iso);
    final diff = DateTime.now().difference(time);

    if (diff.inMinutes < 1) return "Just now";
    if (diff.inMinutes < 60) return "${diff.inMinutes}m";
    if (diff.inHours < 24) return "${diff.inHours}h";
    if (diff.inDays < 7) return "${diff.inDays}d";
    return "${(diff.inDays / 7).floor()}w";
  }
}
