
import 'package:flutter/foundation.dart';
import 'package:stories_by_parin/services/admin_service.dart';

import '../models/gallery_member.dart';
import '../models/project_model.dart';

class AdminProvider extends ChangeNotifier {
  final AdminService _adminService = AdminService.adminService;

  List<Map<String, dynamic>> _projects = [];
  List<Map<String, dynamic>> _users = [];
  Map<String, dynamic>? _userDetails;
  List<GalleryMember> _galleryMembers = [];

  int? _selectedUserId;
  int _userDetailsRequestId = 0;
  bool _isLoadingUserDetails = false;
  String? _userDetailsError;
  bool _isLoading = false;
  bool _isLoadingUsers = false;
  bool _isUpdating = false;
  String? _errorMessage;
  String? _actionMessage;
  bool _isLoadingGalleryMembers = false;
  int? _galleryMembersProjectId;
  String? _galleryMembersError;
  bool _isUpdatingGalleryMember = false;
  int? _updatingGalleryMemberId;
  String? _galleryMemberActionError;
  String? _galleryMemberActionMessage;


  List<Map<String, dynamic>> get projects => _projects;
  List<Map<String, dynamic>> get users => _users;
  bool get isLoading => _isLoading;
  bool get isLoadingUsers => _isLoadingUsers;
  bool get isUpdating => _isUpdating;
  String? get errorMessage => _errorMessage;
  String? get actionMessage => _actionMessage;
  List<GalleryMember> get galleryMembers =>
      List.unmodifiable(_galleryMembers);

  bool get isLoadingGalleryMembers => _isLoadingGalleryMembers;

  int? get galleryMembersProjectId => _galleryMembersProjectId;

  String? get galleryMembersError => _galleryMembersError;

  int get totalProjects => _projects.length;

  int get totalGalleries => _projects
      .where((project) => project['gallery_id'] != null)
      .length;

  int get enabledGalleries => _projects
      .where((project) => project['is_enabled'] == true)
      .length;

  bool get isUpdatingGalleryMember => _isUpdatingGalleryMember;

  int? get updatingGalleryMemberId => _updatingGalleryMemberId;

  String? get galleryMemberActionError =>
      _galleryMemberActionError;

  String? get galleryMemberActionMessage =>
      _galleryMemberActionMessage;

  Map<String, dynamic>? get userDetails => _userDetails;

  int? get selectedUserId => _selectedUserId;

  bool get isLoadingUserDetails => _isLoadingUserDetails;

  String? get userDetailsError => _userDetailsError;

  /// Return the selected user's profile.
  Map<String, dynamic>? get selectedUser {
    return _userDetails?['user'] as Map<String, dynamic>?;
  }

  /// Return gallery membership statistics.
  Map<String, dynamic> get userGalleryStatistics {
    return _userDetails?['statistics']
    as Map<String, dynamic>? ??
        {};
  }

  /// Return all galleries assigned to the selected user.
  List<Map<String, dynamic>> get userAssignedGalleries {
    final galleries = _userDetails?['galleries'] as List?;

    if (galleries == null) {
      return [];
    }

    return galleries
        .map(
          (gallery) => Map<String, dynamic>.from(
        gallery as Map,
      ),
    )
        .toList();
  }

  Future<void> loadGalleryMembers(int projectId) async {
    if (_isLoadingGalleryMembers &&
        _galleryMembersProjectId == projectId) {
      return;
    }

    _isLoadingGalleryMembers = true;
    _galleryMembersProjectId = projectId;
    _galleryMembersError = null;
    _galleryMembers = [];
    notifyListeners();

    try {
      _galleryMembers = await _adminService.getAdminGalleryMembers(
        projectId,
      );
    } catch (error) {
      _galleryMembersError = _cleanError(error);
    } finally {
      _isLoadingGalleryMembers = false;
      notifyListeners();
    }
  }

  Future<void> loadUsers() async {
    if (_isLoadingUsers) return;

    _isLoadingUsers = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _users = await _adminService.getAdminUsers();
    } catch (error) {
      _errorMessage = _cleanError(error);
    } finally {
      _isLoadingUsers = false;
      notifyListeners();
    }
  }

  /// Load a registered user's profile and assigned galleries.
  Future<void> loadUserDetails(int userId) async {
    // Avoid duplicate requests for the same user.
    if (_isLoadingUserDetails &&
        _selectedUserId == userId) {
      return;
    }

    // Identify this request so older responses can be ignored.
    final requestId = ++_userDetailsRequestId;

    // Clear the previous user's details when switching users.
    if (_selectedUserId != userId) {
      _userDetails = null;
    }

    _selectedUserId = userId;
    _isLoadingUserDetails = true;
    _userDetailsError = null;

    notifyListeners();

    try {
      // Fetch the selected user's details from FastAPI.
      final details =
      await _adminService.getAdminUserDetails(userId);

      // Ignore responses belonging to an older request.
      if (requestId != _userDetailsRequestId) {
        return;
      }

      _userDetails = details;
    } catch (error) {
      if (requestId != _userDetailsRequestId) {
        return;
      }

      _userDetailsError = _cleanError(error);
    } finally {
      // Only the latest request can reset the loading state.
      if (requestId == _userDetailsRequestId) {
        _isLoadingUserDetails = false;
        notifyListeners();
      }
    }
  }



  /// Load all projects and their gallery statuses.
  Future<void> loadProjects() async {
    if (_isLoading) return;

    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _projects = await _adminService.getAdminProjects();
    } catch (error) {
      _errorMessage = _cleanError(error);
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Create a gallery for an existing project.
  Future<bool> createGallery(int projectId) async {
    if (_isUpdating) return false;

    _isUpdating = true;
    _errorMessage = null;
    _actionMessage = null;
    notifyListeners();

    try {
      await _adminService.createAdminGallery(projectId);

      await _refreshProjectsAfterAction();

      _actionMessage = 'Gallery created successfully.';
      return true;
    } catch (error) {
      _errorMessage = _cleanError(error);
      return false;
    } finally {
      _isUpdating = false;
      notifyListeners();
    }
  }

  /// Enable or disable a project's gallery.
  Future<bool> updateGalleryStatus({
    required int projectId,
    required bool isEnabled,
  }) async {
    if (_isUpdating) return false;

    _isUpdating = true;
    _errorMessage = null;
    _actionMessage = null;
    notifyListeners();

    try {
      await _adminService.updateAdminGalleryStatus(
        projectId: projectId,
        isEnabled: isEnabled,
      );

      await _refreshProjectsAfterAction();

      _actionMessage = isEnabled
          ? 'Gallery enabled successfully.'
          : 'Gallery disabled successfully.';

      return true;
    } catch (error) {
      _errorMessage = _cleanError(error);
      return false;
    } finally {
      _isUpdating = false;
      notifyListeners();
    }
  }

  Future<bool> addGalleryMember({
    required int projectId,
    required String email,
    required GalleryRole role,
  }) async {
    if (_isUpdatingGalleryMember) return false;

    _isUpdatingGalleryMember = true;
    _galleryMemberActionError = null;
    _galleryMemberActionMessage = null;
    notifyListeners();

    try {
      final response = await _adminService.addAdminGalleryMember(
        projectId: projectId,
        email: email.trim(),
        role: role.name,
      );

      // Refresh the list without starting another loading cycle.
      final members =
      await _adminService.getAdminGalleryMembers(projectId);

      _galleryMembers = members;
      _galleryMembersProjectId = projectId;

      _galleryMemberActionMessage =
          response['message']?.toString() ??
              'Gallery access updated successfully.';

      return true;
    } catch (e) {
      _galleryMemberActionError = _cleanError(e);
      return false;
    } finally {
      _isUpdatingGalleryMember = false;
      notifyListeners();
    }
  }

  Future<bool> removeGalleryMember({
    required int projectId,
    required int memberId,
  }) async {
    if (_isUpdatingGalleryMember) return false;

    _isUpdatingGalleryMember = true;
    _updatingGalleryMemberId = memberId;
    _galleryMemberActionError = null;
    _galleryMemberActionMessage = null;
    notifyListeners();

    try {
      await _adminService.removeAdminGalleryMember(
        projectId: projectId,
        memberId: memberId,
      );

      final members =
      await _adminService.getAdminGalleryMembers(projectId);

      _galleryMembers = members;
      _galleryMembersProjectId = projectId;

      _galleryMemberActionMessage =
      'Gallery access removed successfully.';

      return true;
    } catch (e) {
      _galleryMemberActionError = _cleanError(e);
      return false;
    } finally {
      _isUpdatingGalleryMember = false;
      _updatingGalleryMemberId = null;
      notifyListeners();
    }
  }

  /// Change a gallery member's role as a Platform Admin.
  Future<bool> updateGalleryMemberRole({
    required int projectId,
    required int memberId,
    required GalleryRole role,
  }) async {
    // Prevent multiple membership operations at the same time.
    if (_isUpdatingGalleryMember) return false;

    // Set loading state for the selected member.
    _isUpdatingGalleryMember = true;
    _updatingGalleryMemberId = memberId;

    // Clear previous action messages.
    _galleryMemberActionError = null;
    _galleryMemberActionMessage = null;

    notifyListeners();

    try {
      // Send the selected role to the Admin endpoint.
      final response =
      await _adminService.updateAdminGalleryMemberRole(
        projectId: projectId,
        memberId: memberId,
        role: role.name,
      );

      // Refresh the gallery members with their updated roles.
      final members =
      await _adminService.getAdminGalleryMembers(projectId);

      _galleryMembers = members;
      _galleryMembersProjectId = projectId;

      // Store the success message for the UI.
      _galleryMemberActionMessage =
          response['message']?.toString() ??
              'Gallery member role updated successfully.';

      return true;
    } catch (error) {
      // Store the backend error for the UI.
      _galleryMemberActionError = _cleanError(error);

      return false;
    } finally {
      // Reset loading state regardless of success or failure.
      _isUpdatingGalleryMember = false;
      _updatingGalleryMemberId = null;

      notifyListeners();
    }
  }

  void clearGalleryMemberActionMessages() {
    _galleryMemberActionError = null;
    _galleryMemberActionMessage = null;
    notifyListeners();
  }

  /// Refresh the list without replacing the screen with a loader.
  Future<void> _refreshProjectsAfterAction() async {
    _projects = await _adminService.getAdminProjects();
  }

  /// Clear messages after they have been displayed by the UI.
  void clearMessages() {
    _errorMessage = null;
    _actionMessage = null;
    notifyListeners();
  }

  String _cleanError(Object error) {
    return error.toString().replaceFirst('Exception: ', '');
  }
}
