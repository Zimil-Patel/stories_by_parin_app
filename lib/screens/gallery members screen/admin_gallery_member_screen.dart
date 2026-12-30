
import 'dart:ui';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/gallery_member.dart';
import '../../models/project_model.dart';
import '../../providers/admin_provider.dart';
import '../../widgets/app_background.dart';

enum _AdminGalleryMemberAction {
  makeOwner,
  makeViewer,
  remove,
}

class AdminGalleryMembersScreen extends StatefulWidget {
  final int projectId;
  final String projectName;

  const AdminGalleryMembersScreen({
    super.key,
    required this.projectId,
    required this.projectName,
  });

  @override
  State<AdminGalleryMembersScreen> createState() =>
      _AdminGalleryMembersScreenState();
}

class _AdminGalleryMembersScreenState
    extends State<AdminGalleryMembersScreen> {
  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;

      context.read<AdminProvider>().loadGalleryMembers(
        widget.projectId,
      );
    });
  }

  Future<void> _refreshMembers() async {
    await context.read<AdminProvider>().loadGalleryMembers(
      widget.projectId,
    );
  }

  Future<void> _showAddMemberDialog() async {
    String enteredEmail = '';
    GalleryRole selectedRole = GalleryRole.viewer;
    final formKey = GlobalKey<FormState>();

    final result = await showDialog<({String email, GalleryRole role})>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: const Text('Add gallery member'),
              content: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextFormField(
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: TextInputAction.done,
                      autofocus: true,
                      decoration: const InputDecoration(
                        labelText: 'Email address',
                        hintText: 'user@example.com',
                        prefixIcon: Icon(Icons.email_outlined),
                      ),
                      onChanged: (value) {
                        enteredEmail = value;
                      },
                      validator: (value) {
                        final email = value?.trim() ?? '';
                        final emailPattern =
                        RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

                        if (email.isEmpty) {
                          return 'Enter an email address.';
                        }

                        if (!emailPattern.hasMatch(email)) {
                          return 'Enter a valid email address.';
                        }

                        return null;
                      },
                    ),
                    const SizedBox(height: 20),
                    Text(
                      'Gallery role',
                      style: Theme.of(context).textTheme.labelLarge,
                    ),
                    const SizedBox(height: 8),
                    DropdownButtonFormField<GalleryRole>(
                      initialValue: selectedRole,
                      decoration: const InputDecoration(
                        prefixIcon: Icon(Icons.admin_panel_settings_outlined),
                        border: OutlineInputBorder(),
                      ),
                      items: const [
                        DropdownMenuItem(
                          value: GalleryRole.viewer,
                          child: Text('Viewer'),
                        ),
                        DropdownMenuItem(
                          value: GalleryRole.owner,
                          child: Text('Owner'),
                        ),
                      ],
                      onChanged: (role) {
                        if (role == null) return;

                        setDialogState(() {
                          selectedRole = role;
                        });
                      },
                    ),
                    const SizedBox(height: 8),
                    Text(
                      selectedRole == GalleryRole.owner
                          ? 'Owners can manage gallery membership.'
                          : 'Viewers can access gallery photos.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () =>
                      Navigator.of(dialogContext).pop(),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed: () {
                    if (!formKey.currentState!.validate()) return;

                    Navigator.of(dialogContext).pop((
                    email: enteredEmail.trim(),
                    role: selectedRole,
                    ));
                  },
                  child: const Text('Add member'),
                ),
              ],
            );
          },
        );
      },
    );

    if (!mounted || result == null) return;

    final provider = context.read<AdminProvider>();

    final success = await provider.addGalleryMember(
      projectId: widget.projectId,
      email: result.email,
      role: result.role,
    );

    if (!mounted) return;

    final message = success
        ? provider.galleryMemberActionMessage ??
        'Gallery access updated successfully.'
        : provider.galleryMemberActionError ??
        'Could not add gallery member.';

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  /// Confirm and update a gallery member's role as Admin.
  Future<void> _confirmAndChangeRole({
    required GalleryMember member,
    required GalleryRole newRole,
  }) async {
    final newRoleLabel =
    newRole == GalleryRole.owner ? 'Owner' : 'Viewer';

    final description = newRole == GalleryRole.owner
        ? 'Owners can manage gallery membership and invitations.'
        : 'Viewers can access gallery photos but cannot manage members.';

    // Ask for confirmation before changing permissions.
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Change member role?'),
        content: Text(
          'Change ${member.email} to $newRoleLabel?\n\n'
              '$description',
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.of(dialogContext).pop(false);
            },
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              Navigator.of(dialogContext).pop(true);
            },
            child: const Text('Confirm'),
          ),
        ],
      ),
    );

    if (!mounted || confirmed != true) return;

    final provider = context.read<AdminProvider>();

    // Update the member using the Admin endpoint.
    final success = await provider.updateGalleryMemberRole(
      projectId: widget.projectId,
      memberId: member.id,
      role: newRole,
    );

    if (!mounted) return;

    // Display the result of the operation.
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          success
              ? '${member.email} is now a $newRoleLabel.'
              : provider.galleryMemberActionError ??
              'Could not update the member role.',
        ),
      ),
    );
  }

  Future<void> _confirmRemoveMember(GalleryMember member) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Remove gallery access?'),
          content: Text(
            'Remove ${member.email} from "${widget.projectName}"?\n\n'
                'They will no longer have access to this gallery.',
          ),
          actions: [
            TextButton(
              onPressed: () =>
                  Navigator.of(dialogContext).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () =>
                  Navigator.of(dialogContext).pop(true),
              child: const Text('Remove access'),
            ),
          ],
        );
      },
    );

    if (!mounted || confirmed != true) return;

    final provider = context.read<AdminProvider>();

    final success = await provider.removeGalleryMember(
      projectId: widget.projectId,
      memberId: member.id,
    );

    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          success
              ? 'Access removed for ${member.email}.'
              : provider.galleryMemberActionError ??
              'Could not remove gallery access.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AdminProvider>();

    final isCurrentProject =
        provider.galleryMembersProjectId == widget.projectId;

    final isLoading =
        !isCurrentProject || provider.isLoadingGalleryMembers;

    final members = isCurrentProject
        ? provider.galleryMembers
        : <GalleryMember>[];

    final error = isCurrentProject
        ? provider.galleryMembersError
        : null;

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(kToolbarHeight),
        child: ClipRect(
          child: BackdropFilter(
            filter: ImageFilter.blur(
              sigmaX: 50,
              sigmaY: 8,
            ),
            child: AppBar(
              scrolledUnderElevation: 0,
              backgroundColor: Colors.white24,
              title: const Text('Gallery Members'),
              actions: [
                IconButton(
                  tooltip: 'Add member',
                  onPressed: provider.isUpdatingGalleryMember
                      ? null
                      : _showAddMemberDialog,
                  icon: const Icon(Icons.person_add_alt_1_outlined),
                ),
              ],
            ),
          ),
        ),
      ),
      body: AppBackground(
        child: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.projectName,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${members.length} '
                          '${members.length == 1 ? 'member' : 'members'} '
                          'and invitations',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Builder(
                  builder: (context) {
                    if (isLoading) {
                      return const Center(
                        child: CircularProgressIndicator(),
                      );
                    }

                    if (error != null) {
                      return _buildError(context, error);
                    }

                    if (members.isEmpty) {
                      return RefreshIndicator(
                        onRefresh: _refreshMembers,
                        child: ListView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 24,
                          ),
                          children: [
                            const SizedBox(height: 130),
                            const Icon(
                              Icons.people_outline,
                              size: 60,
                            ),
                            const SizedBox(height: 16),
                            Text(
                              'No gallery members yet',
                              textAlign: TextAlign.center,
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Add a member by email to grant gallery access.',
                              textAlign: TextAlign.center,
                              style: Theme.of(context).textTheme.bodyMedium,
                            ),
                            const SizedBox(height: 20),
                            Center(
                              child: FilledButton.icon(
                                onPressed: _showAddMemberDialog,
                                icon: const Icon(Icons.person_add_outlined),
                                label: const Text('Add member'),
                              ),
                            ),
                          ],
                        ),
                      );
                    }

                    return RefreshIndicator(
                      onRefresh: _refreshMembers,
                      child: ListView.separated(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                        itemCount: members.length,
                        separatorBuilder: (_, __) =>
                        const SizedBox(height: 8),
                        itemBuilder: (context, index) {
                          final member = members[index];

                          return _buildMemberTile(
                            context,
                            member,
                            provider,
                          );
                        },
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
      floatingActionButton: members.isNotEmpty
          ? FloatingActionButton.extended(
        onPressed: provider.isUpdatingGalleryMember
            ? null
            : _showAddMemberDialog,
        icon: const Icon(Icons.person_add_alt_1),
        label: const Text('Add member'),
      )
          : null,
    );
  }

  Widget _buildMemberTile(
      BuildContext context,
      GalleryMember member,
      AdminProvider provider,
      ) {
    final theme = Theme.of(context);
    final hasPhoto = member.photoUrl != null &&
        member.photoUrl!.trim().isNotEmpty;

    // Show loading for either role changes or removal.
    final isBusy = provider.isUpdatingGalleryMember &&
        provider.updatingGalleryMemberId == member.id;

    final roleLabel = member.role?.name ?? 'Unknown';

    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 8,
        ),
        leading: ClipOval(
          child: SizedBox(
            width: 48,
            height: 48,
            child: hasPhoto
                ? CachedNetworkImage(
              imageUrl: member.photoUrl!,
              fit: BoxFit.cover,
              placeholder: (_, __) => _defaultAvatar(context),
              errorWidget: (_, __, ___) => _defaultAvatar(context),
            )
                : _defaultAvatar(context),
          ),
        ),
        title: Text(
          member.displayName,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                member.email,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  _buildBadge(
                    context,
                    roleLabel,
                    icon: Icons.shield_outlined,
                  ),
                  _buildBadge(
                    context,
                    member.isRegistered
                        ? 'Registered'
                        : 'Pending invitation',
                    icon: member.isRegistered
                        ? Icons.check_circle_outline
                        : Icons.schedule,
                  ),
                ],
              ),
            ],
          ),
        ),
        trailing: isBusy
            ? const SizedBox(
          width: 22,
          height: 22,
          child: CircularProgressIndicator(strokeWidth: 2),
        )
            : PopupMenuButton<_AdminGalleryMemberAction>(
          tooltip: 'Manage member',
          enabled: !provider.isUpdatingGalleryMember,

          // Handle the selected management action.
          onSelected: (action) {
            switch (action) {
              case _AdminGalleryMemberAction.makeOwner:
                _confirmAndChangeRole(
                  member: member,
                  newRole: GalleryRole.owner,
                );
                break;

              case _AdminGalleryMemberAction.makeViewer:
                _confirmAndChangeRole(
                  member: member,
                  newRole: GalleryRole.viewer,
                );
                break;

              case _AdminGalleryMemberAction.remove:
                _confirmRemoveMember(member);
                break;
            }
          },

          itemBuilder: (context) => [
            // Promote a Viewer to Owner.
            if (member.role == GalleryRole.viewer)
              const PopupMenuItem<_AdminGalleryMemberAction>(
                value: _AdminGalleryMemberAction.makeOwner,
                child: Row(
                  children: [
                    Icon(Icons.admin_panel_settings_outlined),
                    SizedBox(width: 10),
                    Text('Make Owner'),
                  ],
                ),
              ),

            // Admins can demote any Owner.
            if (member.role == GalleryRole.owner)
              const PopupMenuItem<_AdminGalleryMemberAction>(
                value: _AdminGalleryMemberAction.makeViewer,
                child: Row(
                  children: [
                    Icon(Icons.person_outline),
                    SizedBox(width: 10),
                    Text('Make Viewer'),
                  ],
                ),
              ),

            // Preserve the existing remove access functionality.
            PopupMenuItem<_AdminGalleryMemberAction>(
              value: _AdminGalleryMemberAction.remove,
              child: Row(
                children: [
                  Icon(
                    Icons.person_remove_outlined,
                    color: theme.colorScheme.error,
                    size: 20,
                  ),
                  const SizedBox(width: 10),
                  Text(
                    'Remove access',
                    style: TextStyle(
                      color: theme.colorScheme.error,
                    ),
                  ),
                ],
              ),
            ),
          ],

          icon: const Icon(Icons.more_vert),
        ),
      ),
    );
  }

  Widget _buildBadge(
      BuildContext context,
      String label, {
        required IconData icon,
      }) {
    final theme = Theme.of(context);

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 8,
        vertical: 5,
      ),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            size: 14,
            color: theme.colorScheme.onSurfaceVariant,
          ),
          const SizedBox(width: 4),
          Text(
            label,
            style: theme.textTheme.labelSmall,
          ),
        ],
      ),
    );
  }

  Widget _defaultAvatar(BuildContext context) {
    return ColoredBox(
      color: Colors.black12,
      child: Center(
        child: Icon(
          Icons.person_outline,
          size: 28,
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }

  Widget _buildError(BuildContext context, String error) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.error_outline,
              size: 48,
            ),
            const SizedBox(height: 12),
            const Text(
              'Could not load gallery members.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              error,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: _refreshMembers,
              icon: const Icon(Icons.refresh),
              label: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }
}
