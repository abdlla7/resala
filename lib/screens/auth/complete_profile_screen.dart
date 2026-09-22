import 'package:animate_do/animate_do.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../blocs/auth/auth_bloc.dart';
import '../../constants/app_strings.dart';
import '../../models/student_entity.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Complete-profile screen  — served at `/complete-profile`
// ─────────────────────────────────────────────────────────────────────────────
//
// Three UI phases, each driven by an [AuthState]:
//
//   Phase 1 — [ProfileIncomplete]    → phone number search field
//   Phase 2 — [SiblingChoiceNeeded]  → list of matching student cards
//   Phase 3 — [NewStudentFormReady]  → new-student registration form
//
// [AuthLoading] shows a full-screen spinner.
// [AuthFailure] fires the error snackbar via the listener; the builder
//   ignores it (buildWhen) so the current phase stays on screen.
// ─────────────────────────────────────────────────────────────────────────────

class CompleteProfileScreen extends StatefulWidget {
  const CompleteProfileScreen({super.key});

  @override
  State<CompleteProfileScreen> createState() => _CompleteProfileScreenState();
}

class _CompleteProfileScreenState extends State<CompleteProfileScreen> {
  // Phase 1
  final _phoneController = TextEditingController();

  // Phase 3
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  String? _selectedGrade;
  String? _selectedCenter;

  @override
  void dispose() {
    _phoneController.dispose();
    _nameController.dispose();
    super.dispose();
  }

  // ── Bloc dispatchers ───────────────────────────────────────────────────

  void _searchByPhone(BuildContext context) {
    final phone = _phoneController.text.trim();
    if (phone.length < 10) {
      _showError(context, AppStrings.phoneValidationError);
      return;
    }
    context.read<AuthBloc>().add(PhoneSearchRequested(phone: phone));
  }

  void _selectStudent(BuildContext context, String docId) {
    context.read<AuthBloc>().add(ExistingStudentSelected(docId: docId));
  }

  void _goToNewStudentForm(BuildContext context, String phone) {
    context.read<AuthBloc>().add(NewStudentRequested(phone: phone));
  }

  void _submitNewStudent(BuildContext context, String phone) {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedGrade == null) {
      _showError(context, AppStrings.selectGrade);
      return;
    }
    if (_selectedCenter == null) {
      _showError(context, AppStrings.centerValidationError);
      return;
    }
    context.read<AuthBloc>().add(CompleteProfileSubmitted(
          name: _nameController.text.trim(),
          phone: phone,
          grade: _selectedGrade!,
          centerName: _selectedCenter!,
        ));
  }

  void _showError(BuildContext context, String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Theme.of(context).colorScheme.error,
      ),
    );
  }

  // ── Build ──────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<AuthBloc, AuthState>(
      // Don't replace the current phase on error — just show a snackbar.
      buildWhen: (_, curr) => curr is! AuthFailure,
      listenWhen: (_, curr) => curr is AuthFailure,
      listener: (context, state) {
        if (state is AuthFailure) _showError(context, state.message);
      },
      builder: (context, state) {
        // ── Loading ──────────────────────────────────────────────────────
        if (state is AuthLoading) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        // ── Phase 2: sibling picker ──────────────────────────────────────
        if (state is SiblingChoiceNeeded) {
          return _SiblingPickerPage(
            students: state.students,
            onSelect: (docId) => _selectStudent(context, docId),
            onNewStudent: () =>
                _goToNewStudentForm(context, state.phone),
          );
        }

        // ── Phase 3: new student form ────────────────────────────────────
        if (state is NewStudentFormReady) {
          return _NewStudentFormPage(
            phone: state.phone,
            formKey: _formKey,
            nameController: _nameController,
            selectedGrade: _selectedGrade,
            selectedCenter: _selectedCenter,
            onGradeChanged: (v) => setState(() => _selectedGrade = v),
            onCenterChanged: (v) => setState(() => _selectedCenter = v),
            onSubmit: () => _submitNewStudent(context, state.phone),
          );
        }

        // ── Phase 1 (default): phone search ─────────────────────────────
        return _PhoneSearchPage(
          controller: _phoneController,
          onSearch: () => _searchByPhone(context),
        );
      },
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Phase 1 — Phone search
// ─────────────────────────────────────────────────────────────────────────────

class _PhoneSearchPage extends StatelessWidget {
  const _PhoneSearchPage({
    required this.controller,
    required this.onSearch,
  });

  final TextEditingController controller;
  final VoidCallback onSearch;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 40, 24, 40),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // Header icon
              FadeInDown(
                child: Container(
                  width: 72,
                  height: 72,
                  decoration: BoxDecoration(
                    color: Theme.of(context)
                        .colorScheme
                        .primary
                        .withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.phone_android_rounded,
                    color: Theme.of(context).colorScheme.primary,
                    size: 36,
                  ),
                ),
              ),
              const SizedBox(height: 20),

              FadeInDown(
                delay: const Duration(milliseconds: 80),
                child: Text(
                  AppStrings.completeYourProfile,
                  style: GoogleFonts.lexend(
                    fontSize: 26,
                    fontWeight: FontWeight.bold,
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
              const SizedBox(height: 6),

              FadeInDown(
                delay: const Duration(milliseconds: 140),
                child: Text(
                  AppStrings.phoneSearchHint,
                  style: TextStyle(
                    fontSize: 14,
                    color: Theme.of(context)
                        .colorScheme
                        .onSurface
                        .withValues(alpha: 0.6),
                    height: 1.5,
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
              const SizedBox(height: 40),

              // Phone field
              FadeInUp(
                delay: const Duration(milliseconds: 200),
                child: _OutlinedField(
                  controller: controller,
                  label: AppStrings.phoneNumberLabel,
                  hint: AppStrings.studentPhoneHint,
                  prefixIcon: Icons.phone_outlined,
                  keyboardType: TextInputType.phone,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                ),
              ),
              const SizedBox(height: 28),

              // Search button
              FadeInUp(
                delay: const Duration(milliseconds: 260),
                child: SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: FilledButton.icon(
                    icon: const Icon(Icons.search_rounded),
                    label: Text(
                      AppStrings.searchButton,
                      style: GoogleFonts.lexend(
                          fontSize: 16, fontWeight: FontWeight.w600),
                    ),
                    onPressed: onSearch,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Phase 2 — Sibling / twin picker
// ─────────────────────────────────────────────────────────────────────────────

class _SiblingPickerPage extends StatelessWidget {
  const _SiblingPickerPage({
    required this.students,
    required this.onSelect,
    required this.onNewStudent,
  });

  final List<StudentEntity> students;
  final ValueChanged<String> onSelect;
  final VoidCallback onNewStudent;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 32, 24, 4),
              child: FadeInDown(
                child: Text(
                  AppStrings.selectYourProfile,
                  style: GoogleFonts.lexend(
                    fontSize: 26,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
              child: FadeInDown(
                delay: const Duration(milliseconds: 80),
                child: Text(
                  AppStrings.siblingPickerSubtitle,
                  style: TextStyle(
                    fontSize: 14,
                    color: Theme.of(context)
                        .colorScheme
                        .onSurface
                        .withValues(alpha: 0.65),
                    height: 1.6,
                  ),
                ),
              ),
            ),

            // Student cards
            Expanded(
              child: ListView.separated(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                itemCount: students.length,
                separatorBuilder: (context, index) => const SizedBox(height: 10),
                itemBuilder: (context, index) {
                  final student = students[index];
                  return FadeInUp(
                    delay: Duration(milliseconds: 100 + index * 60),
                    child: _StudentCard(
                      student: student,
                      onSelect: () => onSelect(student.id),
                    ),
                  );
                },
              ),
            ),

            // "I'm a new student" button
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
              child: FadeInUp(
                delay: Duration(milliseconds: 100 + students.length * 60),
                child: SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.person_add_alt_1_rounded),
                    label: Text(
                      AppStrings.imANewStudent,
                      style: GoogleFonts.lexend(
                          fontSize: 15, fontWeight: FontWeight.w600),
                    ),
                    onPressed: onNewStudent,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StudentCard extends StatelessWidget {
  const _StudentCard({required this.student, required this.onSelect});

  final StudentEntity student;
  final VoidCallback onSelect;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final initials = student.name.trim().isNotEmpty
        ? student.name.trim()[0].toUpperCase()
        : '؟';
    final gradeName = AppStrings.gradeDisplayName(student.grade);

    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: colorScheme.outline.withValues(alpha: 0.25),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            // Avatar
            CircleAvatar(
              radius: 26,
              backgroundColor:
                  colorScheme.primary.withValues(alpha: 0.12),
              child: Text(
                initials,
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: colorScheme.primary,
                ),
              ),
            ),
            const SizedBox(width: 14),

            // Info
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    student.name,
                    style: GoogleFonts.lexend(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      _InfoChip(
                        icon: Icons.school_outlined,
                        label: gradeName,
                      ),
                      _InfoChip(
                        icon: Icons.location_on_outlined,
                        label: student.centerName,
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),

            // Select button
            FilledButton(
              onPressed: onSelect,
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(
                    horizontal: 16, vertical: 10),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              child: Text(
                AppStrings.chooseButton,
                style: GoogleFonts.lexend(fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _InfoChip extends StatelessWidget {
  const _InfoChip({required this.icon, required this.label});
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          icon,
          size: 13,
          color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.5),
        ),
        const SizedBox(width: 3),
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            color: Theme.of(context)
                .colorScheme
                .onSurface
                .withValues(alpha: 0.65),
          ),
        ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Phase 3 — New student registration form
// ─────────────────────────────────────────────────────────────────────────────

class _NewStudentFormPage extends StatelessWidget {
  const _NewStudentFormPage({
    required this.phone,
    required this.formKey,
    required this.nameController,
    required this.selectedGrade,
    required this.selectedCenter,
    required this.onGradeChanged,
    required this.onCenterChanged,
    required this.onSubmit,
  });

  final String phone;
  final GlobalKey<FormState> formKey;
  final TextEditingController nameController;
  final String? selectedGrade;
  final String? selectedCenter;
  final ValueChanged<String?> onGradeChanged;
  final ValueChanged<String?> onCenterChanged;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Form(
          key: formKey,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 32, 24, 40),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header
                FadeInDown(
                  child: Center(
                    child: Container(
                      width: 72,
                      height: 72,
                      decoration: BoxDecoration(
                        color: Theme.of(context)
                            .colorScheme
                            .primary
                            .withValues(alpha: 0.12),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.person_add_alt_1_rounded,
                        color: Theme.of(context).colorScheme.primary,
                        size: 36,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                FadeInDown(
                  delay: const Duration(milliseconds: 80),
                  child: Center(
                    child: Text(
                      AppStrings.newStudentTitle,
                      style: GoogleFonts.lexend(
                        fontSize: 26,
                        fontWeight: FontWeight.bold,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                FadeInDown(
                  delay: const Duration(milliseconds: 140),
                  child: Center(
                    child: Text(
                      AppStrings.newStudentSubtitle,
                      style: TextStyle(
                        fontSize: 14,
                        color: Theme.of(context)
                            .colorScheme
                            .onSurface
                            .withValues(alpha: 0.6),
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
                const SizedBox(height: 32),

                // ── Phone (read-only, pre-filled) ────────────────────────
                FadeInUp(
                  delay: const Duration(milliseconds: 180),
                  child: _OutlinedField(
                    controller: TextEditingController(text: phone),
                    label: AppStrings.phoneNumberLabel,
                    hint: '',
                    prefixIcon: Icons.phone_outlined,
                    readOnly: true,
                  ),
                ),
                const SizedBox(height: 18),

                // ── Full Name ────────────────────────────────────────────
                FadeInUp(
                  delay: const Duration(milliseconds: 220),
                  child: _OutlinedField(
                    controller: nameController,
                    label: AppStrings.fullName,
                    hint: AppStrings.namePlaceholder,
                    prefixIcon: Icons.badge_outlined,
                    validator: (v) =>
                        (v == null || v.trim().isEmpty)
                            ? AppStrings.fillAllFields
                            : null,
                  ),
                ),
                const SizedBox(height: 18),

                // ── Academic Grade ───────────────────────────────────────
                FadeInUp(
                  delay: const Duration(milliseconds: 260),
                  child: _GradeDropdown(
                    value: selectedGrade,
                    onChanged: onGradeChanged,
                  ),
                ),
                const SizedBox(height: 22),

                // ── Center chooser ───────────────────────────────────────
                FadeInUp(
                  delay: const Duration(milliseconds: 300),
                  child: _CenterChips(
                    selected: selectedCenter,
                    onChanged: onCenterChanged,
                  ),
                ),
                const SizedBox(height: 36),

                // ── Submit ───────────────────────────────────────────────
                FadeInUp(
                  delay: const Duration(milliseconds: 340),
                  child: SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: FilledButton(
                      onPressed: onSubmit,
                      child: Text(
                        AppStrings.saveAndContinue,
                        style: GoogleFonts.lexend(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Shared helper widgets
// ─────────────────────────────────────────────────────────────────────────────

/// Styled outlined text field used across phases.
class _OutlinedField extends StatelessWidget {
  const _OutlinedField({
    required this.controller,
    required this.label,
    required this.hint,
    required this.prefixIcon,
    this.keyboardType,
    this.inputFormatters,
    this.validator,
    this.readOnly = false,
  });

  final TextEditingController controller;
  final String label;
  final String hint;
  final IconData prefixIcon;
  final TextInputType? keyboardType;
  final List<TextInputFormatter>? inputFormatters;
  final String? Function(String?)? validator;
  final bool readOnly;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      inputFormatters: inputFormatters,
      readOnly: readOnly,
      validator: validator,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        prefixIcon: Icon(prefixIcon),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        filled: true,
        fillColor: readOnly
            ? Theme.of(context)
                .colorScheme
                .surfaceContainerHighest
                .withValues(alpha: 0.4)
            : Theme.of(context).cardColor,
      ),
    );
  }
}

/// Academic grade dropdown — reuses [AppStrings.gradeDisplayNames].
class _GradeDropdown extends StatelessWidget {
  const _GradeDropdown({required this.value, required this.onChanged});

  final String? value;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 8, right: 4),
          child: Text(
            AppStrings.academicGradeLabel,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: Theme.of(context).colorScheme.onSurface,
            ),
          ),
        ),
        Container(
          decoration: BoxDecoration(
            color: Theme.of(context).cardColor,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: value != null
                  ? Theme.of(context).colorScheme.primary
                  : Theme.of(context)
                      .colorScheme
                      .outline
                      .withValues(alpha: 0.5),
              width: value != null ? 2 : 1,
            ),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: value,
              isExpanded: true,
              hint: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Text(
                  AppStrings.selectGrade,
                  style: TextStyle(
                    color: Theme.of(context)
                        .colorScheme
                        .onSurface
                        .withValues(alpha: 0.4),
                  ),
                ),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 16),
              borderRadius: BorderRadius.circular(12),
              items: AppStrings.gradeDisplayNames.entries.map((e) {
                return DropdownMenuItem<String>(
                  value: e.key,
                  child: Text(e.value),
                );
              }).toList(),
              onChanged: onChanged,
            ),
          ),
        ),
      ],
    );
  }
}

/// Center chooser using single-select [ChoiceChip]s.
class _CenterChips extends StatelessWidget {
  const _CenterChips({required this.selected, required this.onChanged});

  final String? selected;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 12, right: 4),
          child: Text(
            AppStrings.centerLabel,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: colorScheme.onSurface,
            ),
          ),
        ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: AppStrings.centers.map((center) {
            final isSelected = selected == center;
            return ChoiceChip(
              label: Text(center),
              selected: isSelected,
              onSelected: (picked) {
                if (picked) onChanged(center);
              },
              selectedColor:
                  colorScheme.primary.withValues(alpha: 0.15),
              checkmarkColor: colorScheme.primary,
              side: BorderSide(
                color: isSelected
                    ? colorScheme.primary
                    : colorScheme.outline.withValues(alpha: 0.4),
                width: isSelected ? 1.5 : 1,
              ),
              labelStyle: TextStyle(
                fontSize: 13,
                color: isSelected
                    ? colorScheme.primary
                    : colorScheme.onSurface,
                fontWeight:
                    isSelected ? FontWeight.bold : FontWeight.normal,
              ),
            );
          }).toList(),
        ),
      ],
    );
  }
}
