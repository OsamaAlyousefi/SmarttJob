import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:smart_job/domain/models/cv_data_json.dart';
import 'package:smart_job/navigation/app_router.dart';
import 'package:smart_job/services/profile_controller.dart';
import 'package:smart_job/services/supabase_service.dart';

class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  late final TextEditingController _firstName;
  late final TextEditingController _lastName;
  late final TextEditingController _email;
  late final TextEditingController _phone;
  final _currentPw = TextEditingController();
  final _newPw = TextEditingController();
  final _confirmPw = TextEditingController();

  bool _savingProfile = false;
  bool _updatingPw = false;

  @override
  void initState() {
    super.initState();
    final cv = CvStore.current;
    _firstName = TextEditingController(text: cv.firstName);
    _lastName = TextEditingController(text: cv.lastName);
    _email = TextEditingController(text: cv.email);
    _phone = TextEditingController(text: cv.phone);
  }

  @override
  void dispose() {
    _firstName.dispose();
    _lastName.dispose();
    _email.dispose();
    _phone.dispose();
    _currentPw.dispose();
    _newPw.dispose();
    _confirmPw.dispose();
    super.dispose();
  }

  Future<void> _saveProfile() async {
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _savingProfile = true);
    final newEmail = _email.text.trim();
    final updated = CvStore.current.copyWith(
      firstName: _firstName.text.trim(),
      lastName: _lastName.text.trim(),
      email: newEmail,
      phone: _phone.text.trim(),
    );
    var emailConfirmRequired = false;
    try {
      // If the user changed their email, send the auth update first.
      // Supabase emails them a confirmation link; auth.email only flips
      // once they click it. We update cv_data + profiles regardless so
      // the form reflects what they typed.
      final currentAuthEmail =
          Supabase.instance.client.auth.currentUser?.email ?? '';
      if (newEmail.isNotEmpty &&
          newEmail.toLowerCase() != currentAuthEmail.toLowerCase()) {
        await Supabase.instance.client.auth
            .updateUser(UserAttributes(email: newEmail));
        emailConfirmRequired = true;
      }

      await SupabaseService.instance.upsertCvData(updated.toRow());
      CvStore.update(updated);
      await ProfileController.instance.hydrate();
      if (!mounted) return;
      messenger.showSnackBar(SnackBar(
        content: Text(emailConfirmRequired
            ? 'Profile updated. Check your new email to confirm the change.'
            : 'Profile updated'),
      ));
    } catch (_) {
      if (!mounted) return;
      messenger.showSnackBar(SnackBar(
        content:
            const Text("Couldn't save your changes. Please try again."),
        backgroundColor: Theme.of(context).colorScheme.error,
        behavior: SnackBarBehavior.floating,
      ));
    } finally {
      if (mounted) setState(() => _savingProfile = false);
    }
  }

  Future<void> _updatePassword() async {
    final messenger = ScaffoldMessenger.of(context);
    if (_newPw.text.length < 6) {
      messenger.showSnackBar(const SnackBar(
          content: Text('New password must be at least 6 characters')));
      return;
    }
    if (_newPw.text != _confirmPw.text) {
      messenger.showSnackBar(
          const SnackBar(content: Text('Passwords do not match')));
      return;
    }
    setState(() => _updatingPw = true);
    try {
      await Supabase.instance.client.auth
          .updateUser(UserAttributes(password: _newPw.text));
      _currentPw.clear();
      _newPw.clear();
      _confirmPw.clear();
      if (!mounted) return;
      messenger.showSnackBar(
          const SnackBar(content: Text('Password updated')));
    } catch (e) {
      if (!mounted) return;
      messenger.showSnackBar(
          SnackBar(content: Text('Password update failed: $e')));
    } finally {
      if (mounted) setState(() => _updatingPw = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final txt = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Profile'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 24),
          children: [
            Text('Account details', style: txt.titleMedium),
            const SizedBox(height: 12),
            _LabeledField(
              label: 'First name',
              controller: _firstName,
            ),
            const SizedBox(height: 12),
            _LabeledField(
              label: 'Last name',
              controller: _lastName,
            ),
            const SizedBox(height: 12),
            _LabeledField(
              label: 'Email',
              controller: _email,
              keyboardType: TextInputType.emailAddress,
            ),
            const SizedBox(height: 12),
            _LabeledField(
              label: 'Phone',
              controller: _phone,
              keyboardType: TextInputType.phone,
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _savingProfile ? null : _saveProfile,
                child: Text(_savingProfile ? 'Saving…' : 'Save Changes'),
              ),
            ),
            const SizedBox(height: 28),
            Divider(color: cs.outlineVariant),
            const SizedBox(height: 16),
            Text('Change password', style: txt.titleMedium),
            const SizedBox(height: 12),
            _LabeledField(
              label: 'Current password',
              controller: _currentPw,
              obscure: true,
            ),
            const SizedBox(height: 12),
            _LabeledField(
              label: 'New password',
              controller: _newPw,
              obscure: true,
            ),
            const SizedBox(height: 12),
            _LabeledField(
              label: 'Confirm new password',
              controller: _confirmPw,
              obscure: true,
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                onPressed: _updatingPw ? null : _updatePassword,
                child: Text(_updatingPw ? 'Updating…' : 'Update Password'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LabeledField extends StatelessWidget {
  final String label;
  final TextEditingController controller;
  final bool obscure;
  final TextInputType? keyboardType;
  const _LabeledField({
    required this.label,
    required this.controller,
    this.obscure = false,
    this.keyboardType,
  });

  @override
  Widget build(BuildContext context) {
    final txt = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: txt.labelMedium),
        const SizedBox(height: 6),
        TextField(
          controller: controller,
          obscureText: obscure,
          keyboardType: keyboardType,
        ),
      ],
    );
  }
}
