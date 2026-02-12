import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:zuno/features/chat/chat_screen.dart';
import 'package:zuno/services/chat_service.dart';

class SharePostSheet extends StatefulWidget {
  final Map<String, dynamic> post;

  const SharePostSheet({Key? key, required this.post}) : super(key: key);

  @override
  State<SharePostSheet> createState() => _SharePostSheetState();
}

class _SharePostSheetState extends State<SharePostSheet> {
  final SupabaseClient _supabase = Supabase.instance.client;
  final TextEditingController _searchController = TextEditingController();
  List<Map<String, dynamic>> _searchResults = [];
  bool _isLoading = false;
  String _currentQuery = '';

  @override
  void initState() {
    super.initState();
    // Initially load some users (e.g. recent or following)
    _searchUsers('');
  }

  Future<void> _searchUsers(String query) async {
    setState(() {
      _isLoading = true;
      _currentQuery = query;
    });


    try {
      final currentUserId = _supabase.auth.currentUser!.id;
      
      // Build query based on search condition
      final data = query.isNotEmpty
          ? await _supabase
              .from('profiles')
              .select('id, username, handle, avatar_url')
              .neq('id', currentUserId)
              .or('username.ilike.%$query%,handle.ilike.%$query%')
          : await _supabase
              .from('profiles')
              .select('id, username, handle, avatar_url')
              .neq('id', currentUserId)
              .limit(20);
      
      if (mounted) {
        setState(() {
          _searchResults = List<Map<String, dynamic>>.from(data);
          _isLoading = false;
        });
      }
    } catch (e) {
      debugPrint('Error searching users: $e');
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  void _shareToSystem() {
    // Generate a shareable link or text
    // Assuming post structure based on PostCard usage
    final p = widget.post;
    String id = '';
    String caption = '';
    String username = '';

    if (p is Map) {
      id = '${p['id'] ?? p['post_id']}';
      caption = p['caption'] ?? '';
      username = p['username'] ?? '';
    } else {
      // If it's a PostModel object (via reflection or dynamic)
      // For now assume Map from PostCard which passes dynamic
      // But PostCard passes `post` which can be PostModel or Map.
      // Let's assume passed as Map for now or handle dynamic carefully.
      try {
        id = (p as dynamic).id;
        caption = (p as dynamic).caption;
        username = (p as dynamic).username;
      } catch (_) {}
    }

    final String shareText = 'Check out this post by @$username on Zuno!\n\n$caption\n\nhttps://zuno.app/post/$id';
    Share.share(shareText);
  }

  Future<void> _sendToUser(String userId, String username) async {
    // Get or create chat
    try {
      final currentUserId = _supabase.auth.currentUser!.id;
      final chatId = await ChatService().getOrCreateChat(
        currentUserId: currentUserId,
        otherUserId: userId,
      );

      // Construct message
      final p = widget.post;
      String id = '';
      if (p is Map) {
        id = '${p['id'] ?? p['post_id']}';
      } else {
        try {
          id = (p as dynamic).id;
        } catch (_) {}
      }
      
      final String message = 'Check out this post: https://zuno.app/post/$id';

      if (!mounted) return;

      // Navigate to ChatScreen with pre-filled message
      Navigator.pop(context); // Close sheet
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ChatScreen(
            chatId: chatId,
            otherUserId: userId,
            initialMessage: message,
          ),
        ),
      );

    } catch (e) {
      debugPrint('Error preparing chat: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to open chat: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: MediaQuery.of(context).size.height * 0.75,
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: Column(
        children: [
          // Handle
          Center(
            child: Container(
              margin: const EdgeInsets.only(top: 12, bottom: 8),
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey.shade300,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          
          // Header
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: [
                const Text(
                  'Share to',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const Spacer(),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
          ),

          // Search User
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: TextField(
              controller: _searchController,
              onChanged: (val) {
                // Debounce simple
                _searchUsers(val);
              },
              decoration: InputDecoration(
                hintText: 'Search users...',
                prefixIcon: const Icon(Icons.search),
                filled: true,
                fillColor: Colors.grey.shade100,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
                contentPadding: const EdgeInsets.symmetric(vertical: 0),
              ),
            ),
          ),

          // Action Items (Share via...)
          ListTile(
            leading: CircleAvatar(
              backgroundColor: Colors.grey.shade200,
              child: const Icon(Icons.share, color: Colors.black),
            ),
            title: const Text('Share via...'),
            onTap: _shareToSystem,
            trailing: const Icon(Icons.arrow_forward_ios, size: 16, color: Colors.grey),
          ),
          
          const Divider(height: 1),

          // User List
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _searchResults.isEmpty
                    ? const Center(child: Text('No users found'))
                    : ListView.builder(
                        itemCount: _searchResults.length,
                        itemBuilder: (context, index) {
                          final user = _searchResults[index];
                          final username = user['username'] ?? 'User';
                          final handle = user['handle'];
                          final avatarUrl = user['avatar_url'];

                          return ListTile(
                            leading: CircleAvatar(
                              backgroundImage: avatarUrl != null 
                                  ? NetworkImage(avatarUrl) 
                                  : null,
                              backgroundColor: Colors.grey.shade300,
                              child: avatarUrl == null 
                                  ? const Icon(Icons.person, color: Colors.white) 
                                  : null,
                            ),
                            title: Text(username, style: const TextStyle(fontWeight: FontWeight.w600)),
                            subtitle: handle != null ? Text(handle) : null,
                            trailing: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                              decoration: BoxDecoration(
                                color: Colors.blue,
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: const Text(
                                'Send',
                                style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 13),
                              ),
                            ),
                            onTap: () => _sendToUser(user['id'], username),
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }
}
