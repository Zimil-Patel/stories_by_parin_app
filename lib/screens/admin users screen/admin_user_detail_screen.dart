
import 'dart:ui';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:stories_by_parin/models/project_model.dart';
import 'package:stories_by_parin/providers/admin_provider.dart';
import 'package:stories_by_parin/widgets/app_background.dart';

import '../event screen/event_screen.dart';

class AdminUserDetailsScreen extends StatefulWidget {
  final int userId;

  const AdminUserDetailsScreen({
    super.key,
    required this.userId,
  });

  @override
  State<AdminUserDetailsScreen> createState() =>
      _AdminUserDetailsScreenState();
}

class _AdminUserDetailsScreenState
    extends State<AdminUserDetailsScreen> {

  @override
  void initState() {
    super.initState();

    // Load details after the initial widget build.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;

      _loadUserDetails();
    });
  }

  /// Load or refresh the selected user's details.
  Future<void> _loadUserDetails() {
    return context
        .read<AdminProvider>()
        .loadUserDetails(widget.userId);
  }

  /// Open a project using the existing EventScreen.
  void _openProject(Map<String, dynamic> gallery) {
    final project = Project(
      id: gallery['project_id'] as int,
      name: gallery['project_name']?.toString() ??
          'Unnamed Project',
      createdAt: gallery['created_at']?.toString() ?? '',
      galleryId: gallery['id'] as int,
      isGalleryEnabled: gallery['is_enabled'] == true ||
          gallery['is_enabled'] == 1,

      // Do not assign the selected user's gallery role
      // to the currently signed-in Platform Admin.
    );

    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => EventScreen(
          project: project,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBodyBehindAppBar: true,

      // Reuse the existing blurred AppBar design.
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(kToolbarHeight),
        child: ClipRect(
          child: BackdropFilter(
            filter: ImageFilter.blur(
              sigmaX: 50.0,
              sigmaY: 8.0,
            ),
            child: AppBar(
              title: const Text('User Details'),
              scrolledUnderElevation: 0,
              backgroundColor: Colors.white24,
              actions: [
                Consumer<AdminProvider>(
                  builder: (context, admin, child) {
                    return IconButton(
                      tooltip: 'Refresh user details',
                      onPressed: admin.isLoadingUserDetails
                          ? null
                          : () {
                        _loadUserDetails();
                      },
                      icon: const Icon(Icons.refresh_rounded),
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),

      body: AppBackground(
        child: SafeArea(
          child: Consumer<AdminProvider>(
            builder: (context, admin, child) {

              // Never display another user's cached details.
              if (admin.selectedUserId != widget.userId) {
                return const Center(
                  child: CircularProgressIndicator(),
                );
              }

              // Display initial loading state.
              if (admin.isLoadingUserDetails &&
                  admin.userDetails == null) {
                return const Center(
                  child: CircularProgressIndicator(),
                );
              }

              // Display API errors with a retry action.
              if (admin.userDetailsError != null) {
                return _buildErrorState(
                  admin.userDetailsError!,
                );
              }

              final user = admin.selectedUser;

              if (user == null) {
                return const Center(
                  child: CircularProgressIndicator(),
                );
              }

              final statistics =
                  admin.userGalleryStatistics;

              final galleries =
                  admin.userAssignedGalleries;

              return RefreshIndicator(
                onRefresh: _loadUserDetails,
                child: ListView(
                  physics:
                  const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(
                    16, 16, 16, 24,
                  ),
                  children: [

                    // Show progress during refresh.
                    if (admin.isLoadingUserDetails)
                      const LinearProgressIndicator(),

                    _buildUserProfile(user),

                    const SizedBox(height: 16),

                    _buildStatistics(statistics),

                    const SizedBox(height: 24),

                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Assigned Galleries',
                            style: Theme.of(context)
                                .textTheme
                                .titleLarge
                                ?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        Text(
                          '${galleries.length} galleries',
                          style: Theme.of(context)
                              .textTheme
                              .bodySmall,
                        ),
                      ],
                    ),

                    const SizedBox(height: 12),

                    // Display an empty state when the
                    // registered user has no memberships.
                    if (galleries.isEmpty)
                      _buildEmptyState()
                    else
                      ...galleries.map(
                            (gallery) => Padding(
                          padding: const EdgeInsets.only(
                            bottom: 12,
                          ),
                          child: _buildGalleryCard(gallery),
                        ),
                      ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  /// Display the selected user's profile information.
  Widget _buildUserProfile(Map<String, dynamic> user) {
    final firstName =
    (user['first_name'] ?? '').toString().trim();

    final lastName =
    (user['last_name'] ?? '').toString().trim();

    final fullName = '$firstName $lastName'.trim();

    final email = (user['email'] ?? '').toString();

    final photoUrl =
    (user['photo_url'] ?? '').toString().trim();

    final isAdmin =
        user['is_admin'] == true ||
            user['is_admin'] == 1;

    return Card(
      color: Colors.white.withValues(alpha: 0.88),
      elevation: 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
      ),
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            ClipOval(
              child: SizedBox(
                width: 88,
                height: 88,
                child: photoUrl.isNotEmpty
                    ? CachedNetworkImage(
                  imageUrl: photoUrl,
                  fit: BoxFit.cover,
                  placeholder: (_, __) =>
                      _defaultAvatar(),
                  errorWidget: (_, __, ___) =>
                      _defaultAvatar(),
                )
                    : _defaultAvatar(),
              ),
            ),

            const SizedBox(height: 16),

            Text(
              fullName.isEmpty
                  ? 'Unnamed User'
                  : fullName,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w600,
              ),
            ),

            const SizedBox(height: 6),

            Text(
              email,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.grey.shade700,
              ),
            ),

            const SizedBox(height: 12),

            Chip(
              avatar: Icon(
                isAdmin
                    ? Icons.verified_user_outlined
                    : Icons.person_outline,
                size: 18,
              ),
              label: Text(
                isAdmin ? 'Platform Admin' : 'User',
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Display the gallery membership statistics.
  Widget _buildStatistics(
      Map<String, dynamic> statistics,
      ) {
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: _buildStatisticCard(
                title: 'Galleries',
                value: statistics['total_galleries'] ?? 0,
                icon: Icons.photo_library_outlined,
              ),
            ),

            const SizedBox(width: 8),

            Expanded(
              child: _buildStatisticCard(
                title: 'Owner',
                value: statistics['owner_galleries'] ?? 0,
                icon: Icons.admin_panel_settings_outlined,
              ),
            ),

            const SizedBox(width: 8),

            Expanded(
              child: _buildStatisticCard(
                title: 'Viewer',
                value: statistics['viewer_galleries'] ?? 0,
                icon: Icons.visibility_outlined,
              ),
            ),
          ],
        ),

        const SizedBox(height: 12),

        Card(
          color: Colors.white.withValues(alpha: 0.88),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Expanded(
                  child: _buildStatusCount(
                    label: 'Enabled',
                    count:
                    statistics['enabled_galleries'] ?? 0,
                    color: Colors.green.shade700,
                    icon: Icons.check_circle_outline,
                  ),
                ),

                const SizedBox(width: 8),

                Expanded(
                  child: _buildStatusCount(
                    label: 'Disabled',
                    count:
                    statistics['disabled_galleries'] ?? 0,
                    color: Colors.red.shade700,
                    icon: Icons.cancel_outlined,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  /// Reusable statistic card.
  Widget _buildStatisticCard({
    required String title,
    required Object value,
    required IconData icon,
  }) {
    return Card(
      margin: EdgeInsets.zero,
      color: Colors.white.withValues(alpha: 0.88),
      elevation: 1,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: 8,
          vertical: 16,
        ),
        child: Column(
          children: [
            Icon(
              icon,
              size: 26,
              color: Theme.of(context).colorScheme.primary,
            ),

            const SizedBox(height: 8),

            Text(
              value.toString(),
              style: const TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.bold,
              ),
            ),

            const SizedBox(height: 4),

            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }

  /// Display an enabled or disabled gallery count.
  Widget _buildStatusCount({
    required String label,
    required Object count,
    required Color color,
    required IconData icon,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(
          icon,
          color: color,
          size: 18,
        ),

        const SizedBox(width: 6),

        Flexible(
          child: Text(
            '$label: $count',
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }

  /// Display a gallery and the selected user's membership.
  Widget _buildGalleryCard(
      Map<String, dynamic> gallery,
      ) {
    final projectName =
        gallery['project_name']?.toString() ??
            'Unnamed Project';

    final role = gallery['role']?.toString();

    final roleLabel = role == 'owner'
        ? 'Owner'
        : role == 'viewer'
        ? 'Viewer'
        : 'Unknown';

    final isEnabled =
        gallery['is_enabled'] == true ||
            gallery['is_enabled'] == 1;

    final statusColor = isEnabled
        ? Colors.green.shade700
        : Colors.red.shade700;

    return Card(
      margin: EdgeInsets.zero,
      color: Colors.white.withValues(alpha: 0.88),
      elevation: 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: Theme.of(context)
                        .colorScheme
                        .primary
                        .withValues(alpha: 0.10),
                    borderRadius:
                    BorderRadius.circular(12),
                  ),
                  child: Icon(
                    Icons.photo_library_outlined,
                    color: Theme.of(context)
                        .colorScheme
                        .primary,
                  ),
                ),

                const SizedBox(width: 12),

                Expanded(
                  child: Text(
                    projectName,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 12),

            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                Chip(
                  avatar: Icon(
                    role == 'owner'
                        ? Icons.admin_panel_settings_outlined
                        : Icons.visibility_outlined,
                    size: 16,
                  ),
                  label: Text(roleLabel),
                ),

                Chip(
                  backgroundColor:
                  statusColor.withValues(alpha: 0.10),
                  side: BorderSide.none,
                  avatar: Icon(
                    isEnabled
                        ? Icons.check_circle_outline
                        : Icons.cancel_outlined,
                    size: 16,
                    color: statusColor,
                  ),
                  label: Text(
                    isEnabled ? 'Enabled' : 'Disabled',
                    style: TextStyle(
                      color: statusColor,
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 12),

            // Platform Admins can open enabled
            // and disabled projects.
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () => _openProject(gallery),
                icon: const Icon(
                  Icons.folder_open_outlined,
                ),
                label: const Text('View Project'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Fallback avatar when a profile image is unavailable.
  Widget _defaultAvatar() {
    return ColoredBox(
      color: Colors.black12,
      child: Center(
        child: Icon(
          Icons.person_outline,
          size: 44,
          color: Colors.grey.shade700,
        ),
      ),
    );
  }

  /// Display the empty gallery membership state.
  Widget _buildEmptyState() {
    return Card(
      color: Colors.white.withValues(alpha: 0.88),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
      child: const Padding(
        padding: EdgeInsets.all(32),
        child: Column(
          children: [
            Icon(
              Icons.photo_library_outlined,
              size: 48,
              color: Colors.grey,
            ),

            SizedBox(height: 16),

            Text(
              'No assigned galleries',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w600,
              ),
            ),

            SizedBox(height: 8),

            Text(
              'This user has not been assigned '
                  'to any galleries yet.',
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  /// Display an API error and allow the Admin to retry.
  Widget _buildErrorState(String message) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.error_outline_rounded,
              size: 52,
              color: Theme.of(context).colorScheme.error,
            ),

            const SizedBox(height: 16),

            const Text(
              'Unable to load user details',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w600,
              ),
            ),

            const SizedBox(height: 8),

            Text(
              message,
              textAlign: TextAlign.center,
            ),

            const SizedBox(height: 20),

            FilledButton.icon(
              onPressed: () {
                _loadUserDetails();
              },
              icon: const Icon(Icons.refresh),
              label: const Text('Try Again'),
            ),
          ],
        ),
      ),
    );
  }
}
