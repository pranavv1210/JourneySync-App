import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_cropper/image_cropper.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../theme/app_theme.dart';
import '../widgets/premium/glass_card.dart';
import '../widgets/premium/premium_button.dart';
import '../widgets/premium/premium_toast.dart';
import '../widgets/app_dialog.dart';
import '../widgets/journey_screen.dart';
import '../widgets/ride_loading_indicator.dart';
import '../services/supabase_service.dart';
import '../services/photo_crop_service.dart';

class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final _nameController = TextEditingController();
  final _bikeController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _locationController = TextEditingController();
  final _bioController = TextEditingController();
  final SupabaseService _supabaseService = SupabaseService();

  bool _loading = true;
  bool _saving = false;
  String _localAvatarPath = '';
  String _initialName = '';
  String _initialBike = '';
  String _initialPhone = '';
  String _initialAvatarPath = '';
  String _initialLocation = '';
  String _initialBio = '';

  bool get _hasUnsavedChanges {
    if (_loading) return false;
    return _nameController.text.trim() != _initialName ||
        _bikeController.text.trim() != _initialBike ||
        _phoneController.text.trim() != _initialPhone ||
        _locationController.text.trim() != _initialLocation ||
        _bioController.text.trim() != _initialBio ||
        _localAvatarPath != _initialAvatarPath;
  }

  @override
  void initState() {
    super.initState();
    _nameController.addListener(_onProfileFieldChanged);
    _bikeController.addListener(_onProfileFieldChanged);
    _phoneController.addListener(_onProfileFieldChanged);
    _locationController.addListener(_onProfileFieldChanged);
    _bioController.addListener(_onProfileFieldChanged);
    _loadProfile();
  }

  void _onProfileFieldChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _loadProfile() async {
    final prefs = await SharedPreferences.getInstance();
    final authUser = Supabase.instance.client.auth.currentUser;
    final authEmail =
        (authUser?.email ?? authUser?.userMetadata?['email'] ?? '')
            .toString()
            .trim()
            .toLowerCase();
    final cachedPhone = prefs.getString('userPhone') ?? '';
    if (!mounted) return;
    final cachedLocal = prefs.getString('localAvatarPath') ?? '';
    final cachedRemote = prefs.getString('userAvatarUrl') ?? '';
    setState(() {
      _nameController.text = prefs.getString('userName') ?? '';
      _bikeController.text = prefs.getString('userBike') ?? '';
      _emailController.text =
          authEmail.isNotEmpty
              ? authEmail
              : (prefs.getString('userEmail') ?? '').trim().toLowerCase();
      _phoneController.text = cachedPhone.contains('@') ? '' : cachedPhone;
      _locationController.text = prefs.getString('userHomeCity') ?? '';
      _bioController.text =
          (authUser?.userMetadata?['rider_bio'] ??
                  prefs.getString('userBio') ??
                  '')
              .toString();
      _initialLocation = _locationController.text.trim();
      _initialBio = _bioController.text.trim();
      _localAvatarPath =
          cachedRemote.trim().isNotEmpty ? cachedRemote.trim() : cachedLocal;
      _initialName = _nameController.text.trim();
      _initialBike = _bikeController.text.trim();
      _initialPhone = _phoneController.text.trim();
      _initialAvatarPath = _localAvatarPath;
      _loading = false;
    });
  }

  Future<void> _pickProfilePhoto() async {
    try {
      final image = await PhotoCropService.pickAndCrop(
        source: ImageSource.gallery,
        title: 'Crop profile photo',
        aspectRatio: const CropAspectRatio(ratioX: 1, ratioY: 1),
        initAspectRatio: CropAspectRatioPreset.square,
        imageQuality: 88,
        maxWidth: 1200,
      );
      if (image == null) return;

      final directory = await getApplicationDocumentsDirectory();
      final profileDir = Directory('${directory.path}/profile');
      if (!profileDir.existsSync()) {
        profileDir.createSync(recursive: true);
      }
      final extension = image.path.split('.').last;
      for (final entity in profileDir.listSync()) {
        if (entity is File && entity.path.contains('avatar.')) {
          await entity.delete();
        }
      }
      final savedPath = '${profileDir.path}/avatar.$extension';
      await File(image.path).copy(savedPath);

      if (!mounted) return;
      setState(() => _localAvatarPath = savedPath);
    } catch (error) {
      if (!mounted) return;
      showPremiumToast(
        context,
        'Could not select photo.',
        type: PremiumToastType.error,
      );
    }
  }

  Future<void> _saveProfile() async {
    if (_saving) return;
    if (_nameController.text.trim().isEmpty) {
      showPremiumToast(
        context,
        'Name cannot be empty',
        type: PremiumToastType.error,
      );
      return;
    }

    setState(() {
      _saving = true;
    });

    try {
      final prefs = await SharedPreferences.getInstance();
      final name = _nameController.text.trim();
      final bike = _bikeController.text.trim();
      final phone = _phoneController.text.trim();
      final email = _emailController.text.trim().toLowerCase();
      final location = _locationController.text.trim();
      final bio = _bioController.text.trim();
      final userId = prefs.getString('userId') ?? '';

      if (location != _initialLocation) {
        await _supabaseService.updateUserHomeCity(
          userId: userId,
          homeCity: location,
        );
        await prefs.setString('userHomeCity', location);
      }
      if (bio != _initialBio) {
        await Supabase.instance.client.auth.updateUser(
          UserAttributes(data: {'rider_bio': bio}),
        );
        await prefs.setString('userBio', bio);
      }

      await prefs.setString('userName', name);
      await prefs.setString('userBike', bike);
      if (email.isNotEmpty) {
        await prefs.setString('userEmail', email);
      }
      await prefs.setString('userPhone', phone);
      if (_localAvatarPath.isNotEmpty && !_localAvatarPath.startsWith('http')) {
        await prefs.setString('localAvatarPath', _localAvatarPath);
      }

      if (userId.isNotEmpty) {
        try {
          final updated = await _supabaseService.updateUserProfile(
            userId: userId,
            name: name,
            bike: bike,
          );
          await prefs.setString(
            'userName',
            (updated['name'] ?? name).toString(),
          );
          await prefs.setString(
            'userBike',
            (updated['bike'] ?? bike).toString(),
          );
          await prefs.setString('userPhone', phone);
          await _syncAvatarToSupabase(userId, prefs);
        } catch (e) {
          debugPrint('Error updating profile in Supabase: $e');
          // Non-blocking if offline
        }
      }

      if (!mounted) return;
      setState(() {
        _initialName = name;
        _initialBike = bike;
        _initialPhone = phone;
        _initialAvatarPath = _localAvatarPath;
        _initialLocation = location;
        _initialBio = bio;
      });
      showPremiumToast(
        context,
        phone.isEmpty
            ? 'Profile updated successfully'
            : 'Profile saved. Mobile OTP verification will be available soon.',
        type: PremiumToastType.success,
      );
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      showPremiumToast(
        context,
        'Error saving profile',
        type: PremiumToastType.error,
      );
    } finally {
      if (mounted) {
        setState(() {
          _saving = false;
        });
      }
    }
  }

  Future<void> _syncAvatarToSupabase(
    String userId,
    SharedPreferences prefs,
  ) async {
    if (_localAvatarPath.isEmpty ||
        _localAvatarPath.startsWith('http') ||
        !File(_localAvatarPath).existsSync()) {
      return;
    }
    try {
      final bytes = await File(_localAvatarPath).readAsBytes();
      final avatarUrl = await _supabaseService.uploadAvatar(
        userId: userId,
        bytes: bytes,
      );
      await _supabaseService.updateUserAvatar(
        userId: userId,
        avatarUrl: avatarUrl,
      );
      await prefs.setString('userAvatarUrl', avatarUrl);
      await prefs.setString('localAvatarPath', '');
      _localAvatarPath = avatarUrl;
    } catch (error) {
      debugPrint('Avatar upload skipped: $error');
    }
  }

  @override
  void dispose() {
    _nameController.removeListener(_onProfileFieldChanged);
    _bikeController.removeListener(_onProfileFieldChanged);
    _phoneController.removeListener(_onProfileFieldChanged);
    _nameController.dispose();
    _bikeController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _locationController.dispose();
    _bioController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_hasUnsavedChanges || _saving,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop || !_hasUnsavedChanges || _saving) return;
        final discard = await showAppConfirmDialog(
          context,
          title: 'Discard changes?',
          message:
              'You have unsaved profile edits. Keep editing or discard them?',
          confirmLabel: 'Discard',
          cancelLabel: 'Keep editing',
          destructive: true,
        );
        if (discard == true && context.mounted) {
          Navigator.pop(context);
        }
      },
      child: Scaffold(
        backgroundColor: AppColors.background,
        body: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.xl,
                  AppSpacing.lg,
                  AppSpacing.xl,
                  AppSpacing.sm,
                ),
                child: const JourneyHeader(
                  surface: true,
                  leading: JourneyBackButton(
                    icon: Icons.close_rounded,
                    tooltip: 'Cancel',
                  ),
                  title: 'Edit profile',
                ),
              ),

              Expanded(
                child:
                    _loading
                        ? const Center(
                          child: RideLoadingIndicator(label: 'Loading profile'),
                        )
                        : SingleChildScrollView(
                          padding: const EdgeInsets.all(AppSpacing.xl),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              GlassCard(
                                padding: const EdgeInsets.all(AppSpacing.xl),
                                elevated: true,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    _buildEditablePhotoHero(),
                                    const SizedBox(height: AppSpacing.xl),
                                    Text(
                                      'Rider name',
                                      style: AppTypography.labelMedium.copyWith(
                                        color: AppColors.textSecondary,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    TextField(
                                      controller: _nameController,
                                      style: _inputTextStyle(),
                                      decoration: _inputDecoration(
                                        'Enter your name',
                                      ),
                                    ),
                                    const SizedBox(height: 20),
                                    TextField(
                                      controller: _locationController,
                                      maxLength: 100,
                                      decoration: _inputDecoration(
                                        'Location',
                                      ).copyWith(labelText: 'Location'),
                                    ),
                                    const SizedBox(height: 12),
                                    TextField(
                                      controller: _bioController,
                                      maxLength: 240,
                                      maxLines: 3,
                                      decoration: _inputDecoration(
                                        'Bio',
                                      ).copyWith(labelText: 'Bio'),
                                    ),
                                    const SizedBox(height: 20),

                                    Text(
                                      'Vehicle Name',
                                      style: AppTypography.labelMedium.copyWith(
                                        color: AppColors.textSecondary,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    TextField(
                                      controller: _bikeController,
                                      style: _inputTextStyle(),
                                      decoration: _inputDecoration(
                                        'E.g. Royal Enfield Classic 350',
                                      ),
                                    ),
                                    const SizedBox(height: 20),

                                    Text(
                                      'Email ID',
                                      style: AppTypography.labelMedium.copyWith(
                                        color: AppColors.textSecondary,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    TextField(
                                      controller: _emailController,
                                      readOnly: true,
                                      enableInteractiveSelection: false,
                                      style: _inputTextStyle(),
                                      decoration: _inputDecoration(
                                        'Signed in with Google',
                                        suffixIcon: Icons.lock_rounded,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      'This comes from Google sign-in and cannot be changed here.',
                                      style: AppTypography.caption.copyWith(
                                        color: AppColors.textTertiary,
                                      ),
                                    ),
                                    const SizedBox(height: 20),

                                    Text(
                                      'Mobile Number Optional',
                                      style: AppTypography.labelMedium.copyWith(
                                        color: AppColors.textSecondary,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    TextField(
                                      controller: _phoneController,
                                      keyboardType: TextInputType.phone,
                                      style: _inputTextStyle(),
                                      onTap: () {
                                        showPremiumToast(
                                          context,
                                          'OTP verification will be available soon.',
                                          type: PremiumToastType.info,
                                        );
                                      },
                                      decoration: _inputDecoration(
                                        'Add mobile number',
                                        suffixIcon: Icons.sms_outlined,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 32),
                              PremiumButton(
                                label: _saving ? 'Saving...' : 'Save changes',
                                onPressed:
                                    _saving || !_hasUnsavedChanges
                                        ? null
                                        : _saveProfile,
                                disabled: !_hasUnsavedChanges,
                                loading: _saving,
                                variant: PremiumButtonVariant.primary,
                              ),
                            ],
                          ),
                        ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  TextStyle _inputTextStyle() {
    return AppTypography.bodyLarge.copyWith(
      color: AppColors.textPrimary,
      fontWeight: FontWeight.w600,
    );
  }

  InputDecoration _inputDecoration(String hint, {IconData? suffixIcon}) {
    return InputDecoration(
      hintText: hint,
      hintStyle: AppTypography.bodyMedium.copyWith(
        color: AppColors.textTertiary,
      ),
      filled: true,
      fillColor: AppColors.surface,
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        borderSide: const BorderSide(color: AppColors.divider),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        borderSide: const BorderSide(color: AppColors.primary, width: 1.6),
      ),
      suffixIcon:
          suffixIcon == null
              ? null
              : Icon(suffixIcon, color: AppColors.textTertiary, size: 20),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    );
  }

  Widget _buildEditablePhotoHero() {
    final imageProvider = _avatarImageProvider();
    final initial =
        _nameController.text.trim().isNotEmpty
            ? _nameController.text.trim()[0]
            : 'R';

    return GestureDetector(
      onTap: _pickProfilePhoto,
      child: Container(
        height: 220,
        width: double.infinity,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: AppColors.forestDark,
          borderRadius: BorderRadius.circular(AppRadius.xl),
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (imageProvider != null)
              Image(
                image: imageProvider,
                fit: BoxFit.cover,
                alignment: const Alignment(0, -0.22),
                filterQuality: FilterQuality.medium,
              )
            else
              DecoratedBox(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      Color(0xFFF5EEE7),
                      AppColors.forest,
                      AppColors.forestDark,
                    ],
                  ),
                ),
                child: Center(
                  child: Text(
                    initial.toUpperCase(),
                    style: AppTypography.displayLarge.copyWith(
                      color: AppColors.primaryLight.withValues(alpha: 0.72),
                      fontSize: 80,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.transparent,
                    AppColors.forestDark.withValues(alpha: 0.24),
                    AppColors.forestDark.withValues(alpha: 0.82),
                  ],
                  stops: const [0.18, 0.56, 1],
                ),
              ),
            ),
            Positioned(
              right: AppSpacing.md,
              top: AppSpacing.md,
              child: Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.22),
                  ),
                ),
                child: const Icon(
                  Icons.camera_alt_rounded,
                  color: AppColors.textOnDark,
                  size: 20,
                ),
              ),
            ),
            Positioned(
              left: AppSpacing.lg,
              right: AppSpacing.lg,
              bottom: AppSpacing.lg,
              child: Text(
                'Change profile photo',
                style: AppTypography.headlineSmall.copyWith(
                  color: AppColors.textOnDark,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  ImageProvider? _avatarImageProvider() {
    final value = _localAvatarPath.trim();
    if (value.startsWith('http')) return NetworkImage(value);
    if (value.isNotEmpty && File(value).existsSync()) {
      return FileImage(File(value));
    }
    return null;
  }
}
