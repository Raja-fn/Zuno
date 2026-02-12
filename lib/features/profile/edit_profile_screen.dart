import 'package:flutter/material.dart';
import 'package:zuno/models/profile_data.dart';
import 'package:zuno/services/profile_service.dart';
import 'package:zuno/core/design/zuno_colors.dart';

class EditProfileScreen extends StatefulWidget {
  final ProfileData profile;
  const EditProfileScreen({super.key, required this.profile});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final _service = ProfileService();

  late TextEditingController usernameCtrl;
  late TextEditingController handleCtrl;
  late TextEditingController bioCtrl;
  late TextEditingController cityCtrl;
  late TextEditingController collegeCtrl;

  bool saving = false;

  @override
  void initState() {
    super.initState();
    usernameCtrl = TextEditingController(text: widget.profile.username);
    handleCtrl = TextEditingController(text: widget.profile.handle);
    bioCtrl = TextEditingController(text: widget.profile.bio);
    cityCtrl = TextEditingController(text: widget.profile.city);
    collegeCtrl = TextEditingController(text: widget.profile.college);
  }

  @override
  void dispose() {
    usernameCtrl.dispose();
    handleCtrl.dispose();
    bioCtrl.dispose();
    cityCtrl.dispose();
    collegeCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (usernameCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Username cannot be empty')),
      );
      return;
    }

    setState(() => saving = true);

    // Validate handle format
    final handleText = handleCtrl.text.trim();
    if (handleText.isNotEmpty && !handleText.startsWith('@')) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Handle must start with @')),
      );
      setState(() => saving = false);
      return;
    }

    try {
      await _service.updateProfile(
        username: usernameCtrl.text.trim(),
        handle: handleText.isNotEmpty ? handleText : null,
        bio: bioCtrl.text.trim(),
        city: cityCtrl.text.trim(),
        college: collegeCtrl.text.trim(),
        userId: widget.profile.userId,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Profile updated successfully')),
      );
      Navigator.pop(context);
    } catch (e) {
      setState(() => saving = false);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to save profile: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.black),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          "Edit Profile",
          style: TextStyle(
            color: Colors.black,
            fontSize: 20,
            fontWeight: FontWeight.bold,
          ),
        ),
        actions: [
          TextButton(
            onPressed: saving ? null : _save,
            child: saving
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Text(
                    "Save",
                    style: TextStyle(
                      color: ZunoColors.primary,
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Avatar Section
            Center(
              child: Column(
                children: [
                  Stack(
                    children: [
                      CircleAvatar(
                        radius: 50,
                        backgroundColor: Colors.grey.shade200,
                        backgroundImage: widget.profile.avatarUrl.isNotEmpty
                            ? NetworkImage(widget.profile.avatarUrl)
                            : null,
                        child: widget.profile.avatarUrl.isEmpty
                            ? const Icon(Icons.person, size: 50, color: Colors.grey)
                            : null,
                      ),
                      Positioned(
                        bottom: 0,
                        right: 0,
                        child: Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: ZunoColors.primary,
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 2),
                          ),
                          child: const Icon(
                            Icons.camera_alt,
                            size: 18,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: () async {
                      final file = await _service.pickAvatarImage();
                      if (file != null) {
                        await _service.uploadAvatar(file, widget.profile.userId);
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Avatar updated')),
                          );
                        }
                      }
                    },
                    child: const Text('Change Photo'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 32),
            // Form Fields
            _field("Username", usernameCtrl, icon: Icons.person),
            const SizedBox(height: 20),
            _field("Handle (e.g., @username)", handleCtrl, icon: Icons.alternate_email, helperText: "Your unique identifier for search"),
            const SizedBox(height: 20),
            _field("Bio", bioCtrl, maxLines: 4, icon: Icons.edit),
            const SizedBox(height: 20),
            _field("City", cityCtrl, icon: Icons.location_on),
            const SizedBox(height: 20),
            _field("College", collegeCtrl, icon: Icons.school),
          ],
        ),
      ),
    );
  }

  Widget _field(String label, TextEditingController ctrl,
      {int maxLines = 1, IconData? icon, String? helperText}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            if (icon != null) ...[
              Icon(icon, size: 18, color: Colors.grey.shade600),
              const SizedBox(width: 8),
            ],
            Text(
              label,
              style: const TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 14,
                color: Colors.black87,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        TextField(
          controller: ctrl,
          maxLines: maxLines,
          decoration: InputDecoration(
            filled: true,
            fillColor: Colors.grey.shade50,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: Colors.grey.shade300),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: Colors.grey.shade300),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: ZunoColors.primary, width: 2),
            ),
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          ),
        ),
        if (helperText != null) ...[
          const SizedBox(height: 4),
          Text(
            helperText,
            style: TextStyle(
              fontSize: 12,
              color: Colors.grey.shade600,
            ),
          ),
        ],
      ],
    );
  }
}
