import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../feed/feed_screen.dart';
import '../search/user_search_screen.dart';
import '../community/community_screen.dart';
import '../notifications/notifications_screen.dart';
import '../profile/profile_screen.dart';
import '../post/post_compose_screen.dart';
import 'jaipur_updates_banner.dart';
import 'package:zuno/config/api_config.dart';
import '../chat/chat_list_screen.dart';
import '../../services/notification_service.dart';

class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _currentIndex = 0; // 0: Home, 1: Search, 2: Community, 3: Chat
  String? _currentUserId;
  int _unreadNotifications = 0;
  Color? _communityPrimaryColor;
  Color? _communitySecondaryColor;

  @override
  void initState() {
    super.initState();
    _currentUserId = Supabase.instance.client.auth.currentUser?.id;
    _loadUnreadCount();
  }

  void _onCommunityMoodChanged(Color primary, Color secondary) {
    setState(() {
      _communityPrimaryColor = primary;
      _communitySecondaryColor = secondary;
    });
  }

  Future<void> _loadUnreadCount() async {
    final count = await NotificationService().getUnreadCount();
    if (mounted) {
      setState(() {
        _unreadNotifications = count;
      });
    }
  }

  Widget _buildNotificationButton() {
    return StreamBuilder<int>(
      stream: Stream.periodic(const Duration(seconds: 5))
          .asyncMap((_) => NotificationService().getUnreadCount()),
      builder: (context, snapshot) {
        final count = snapshot.data ?? _unreadNotifications;
        return Stack(
          children: [
            IconButton(
              icon: const Icon(Icons.notifications),
              onPressed: () async {
                if (_currentUserId != null) {
                  final result = await Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const NotificationsScreen()),
                  );
                  // Refresh count after returning from notifications
                  if (mounted) {
                    _loadUnreadCount();
                  }
                }
              },
            ),
            if (count > 0)
              Positioned(
                right: 8,
                top: 6,
                child: Container(
                  padding: const EdgeInsets.all(2),
                  decoration: BoxDecoration(
                    color: Colors.red,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  constraints: const BoxConstraints(minWidth: 16, minHeight: 16),
                  child: Text(
                    count > 99 ? '99+' : '$count',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 10,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _buildProfileAvatar() {
    return FutureBuilder<Map<String, dynamic>?>(
      future: _currentUserId != null 
          ? Supabase.instance.client.from('profiles').select().eq('id', _currentUserId!).maybeSingle() 
          : Future.value(null),
      builder: (context, snapshot) {
        final profile = snapshot.data;
        final avatarUrl = profile?['avatar_url'] as String?;

        return Padding(
          padding: const EdgeInsets.only(right: 12),
          child: GestureDetector(
            onTap: () {
              if (_currentUserId != null) {
                Navigator.push(context, MaterialPageRoute(builder: (_) => ProfileScreen(userId: _currentUserId!)));
              }
            },
            child: CircleAvatar(
              radius: 16,
              backgroundColor: Colors.grey[200],
              backgroundImage: avatarUrl != null ? NetworkImage(avatarUrl) : null,
              child: avatarUrl == null
                  ? const Icon(Icons.person, color: Colors.grey, size: 20)
                  : null,
            ),
          ),
        );
      },
    );
  }

  Widget _screenForIndex(int index) {
    switch (index) {
      case 0:
        return const FeedScreen(); // Banner is now inside FeedScreen
      case 1:
        return UserSearchScreen();
      case 2:
        return CommunityScreen(onMoodChanged: _onCommunityMoodChanged);
      case 3:
        return ChatListScreen();
      default:
        return FeedScreen();
    }
  }

  Color _getAppBarColor() {
    if (_currentIndex == 2 && _communityPrimaryColor != null) {
      return _communityPrimaryColor!;
    }
    return Theme.of(context).appBarTheme.backgroundColor ?? Colors.blue;
  }

  Color _getBottomNavColor() {
    if (_currentIndex == 2 && _communityPrimaryColor != null) {
      return _communityPrimaryColor!;
    }
    return Colors.white;
  }

  Color _getActiveIconColor() {
    if (_currentIndex == 2 && _communityPrimaryColor != null) {
      return _communityPrimaryColor!;
    }
    return Colors.orange;
  }

  Color _getFABColor() {
    if (_currentIndex == 2 && _communityPrimaryColor != null) {
      return _communityPrimaryColor!;
    }
    return Colors.orange;
  }

  @override
  Widget build(BuildContext context) {
    final appBarColor = _getAppBarColor();
    final bottomNavColor = _getBottomNavColor();
    final activeIconColor = _getActiveIconColor();
    final fabColor = _getFABColor();

    return Scaffold(
      appBar: AppBar(
        title: const Text('ZUNO'),
        backgroundColor: appBarColor,
        foregroundColor: Colors.white,
        elevation: 0,
        actions: [_buildNotificationButton(), _buildProfileAvatar()],
      ),
      body: _screenForIndex(_currentIndex),
      floatingActionButton: _currentIndex == 0
          ? FloatingActionButton(
              onPressed: () async {
                final result = await Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const PostComposeScreen()),
                );
                if (result == true && mounted) {
                  // If result is true, a post was published. 
                  // The StreamBuilder in FeedScreen will catch it automatically,
                  // but we can also trigger a rebuild of the shell if needed.
                  setState(() {});
                }
              },
              backgroundColor: fabColor,
              child: const Icon(Icons.add, color: Colors.white),
            )
          : null,
      floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
      bottomNavigationBar: AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
        child: BottomAppBar(
          color: bottomNavColor,
          elevation: 0,
          child: SizedBox(
            height: 60, // Slightly taller to accommodate larger icon
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                IconButton(
                  icon: Icon(
                    Icons.home,
                    color: _currentIndex == 0 ? activeIconColor : Colors.grey,
                  ),
                  onPressed: () {
                    setState(() {
                      _currentIndex = 0;
                      _communityPrimaryColor = null;
                      _communitySecondaryColor = null;
                    });
                  },
                ),
                IconButton(
                  icon: Icon(
                    Icons.search,
                    color: _currentIndex == 1 ? activeIconColor : Colors.grey,
                  ),
                  onPressed: () {
                    setState(() {
                      _currentIndex = 1;
                      _communityPrimaryColor = null;
                      _communitySecondaryColor = null;
                    });
                  },
                ),
                // Highlighted Community Icon
                GestureDetector(
                  onTap: () => setState(() => _currentIndex = 2),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      ShaderMask(
                        shaderCallback: (bounds) => const LinearGradient(
                          colors: [Colors.purpleAccent, Colors.blueAccent],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ).createShader(bounds),
                        child: Icon(
                          Icons.groups, // Using groups for community
                          size: 32, // "Little big"
                          color: _currentIndex == 2 ? Colors.white : Colors.grey.shade400, 
                          // Note: color is ignored by ShaderMask unless we use BlendMode, 
                          // but here we want the gradient ALWAYS or only when active? 
                          // "mark it little big because i have to show that this is the main thing". 
                          // Let's make it always gradient to stand out.
                        ),
                      ),
                      if (_currentIndex == 2)
                        Container(
                          margin: const EdgeInsets.only(top: 4),
                          width: 4,
                          height: 4,
                          decoration: const BoxDecoration(
                            color: Colors.blueAccent,
                            shape: BoxShape.circle,
                          ),
                        ),
                    ],
                  ),
                ),
                IconButton(
                  icon: Icon(
                    Icons.chat,
                    color: _currentIndex == 3 ? activeIconColor : Colors.grey,
                  ),
                  onPressed: () {
                    setState(() {
                      _currentIndex = 3;
                      _communityPrimaryColor = null;
                      _communitySecondaryColor = null;
                    });
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
