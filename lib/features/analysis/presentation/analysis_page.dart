import 'dart:io';
import 'dart:math';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/di/injector.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/router/app_router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_dialog.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../core/widgets/common.dart';
import '../../history/presentation/cases_cubit.dart';
import '../data/ecg_case.dart';
import 'analysis_cubit.dart';

class AnalysisPage extends StatelessWidget {
  const AnalysisPage({super.key});

  @override
  Widget build(BuildContext context) => BlocProvider(
        create: (_) => AnalysisCubit(sl()),
        child: const _AnalysisView(),
      );
}

class _AnalysisView extends StatefulWidget {
  const _AnalysisView();

  @override
  State<_AnalysisView> createState() => _AnalysisViewState();
}

class _AnalysisViewState extends State<_AnalysisView> {
  static const _maxImages = 4;

  final _form = GlobalKey<FormState>();
  final _code = TextEditingController();
  final _age = TextEditingController();
  final _complaint = TextEditingController();
  final _notes = TextEditingController();
  final List<String> _images = [];
  String _sex = 'male';
  bool _htn = false;
  bool _dm = false;

  @override
  void initState() {
    super.initState();
    _code.addListener(_onCodeChanged); // shows / hides the green check
  }

  void _onCodeChanged() => setState(() {});

  @override
  void dispose() {
    _code.removeListener(_onCodeChanged);
    _code.dispose();
    _age.dispose();
    _complaint.dispose();
    _notes.dispose();
    super.dispose();
  }

  void _generateCode() {
    final r = Random();
    const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    _code.text = 'P-${List.generate(6, (_) => chars[r.nextInt(chars.length)]).join()}';
  }

  Future<void> _pickFromFiles() async {
    final res = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowMultiple: true,
      allowedExtensions: const ['jpg', 'jpeg', 'png'],
    );
    _addImages([for (final f in res?.files ?? const <PlatformFile>[]) if (f.path != null) f.path!]);
  }

  Future<void> _pickFromCamera() async {
    final img = await ImagePicker().pickImage(source: ImageSource.camera, imageQuality: 95);
    if (img != null) _addImages([img.path]);
  }

  void _addImages(List<String> paths) {
    if (paths.isEmpty) return;
    var skipped = false;
    setState(() {
      for (final p in paths) {
        if (_images.contains(p)) continue;
        if (_images.length < _maxImages) {
          _images.add(p);
        } else {
          skipped = true;
        }
      }
    });
    if (skipped) showSnack(context, 'error_max_images', error: true);
  }

  void _comingSoon(String feature) => showComingSoon(context, feature: feature);

  void _run() {
    if (_images.isEmpty) {
      showSnack(context, 'error_no_file', error: true);
      return;
    }
    if (!_form.currentState!.validate()) return;
    String? opt(TextEditingController c) => c.text.trim().isEmpty ? null : c.text.trim();
    context.read<AnalysisCubit>().submit(AnalysisRequest(
          imagePaths: List.of(_images),
          patientCode: _code.text.trim(),
          age: int.parse(_age.text.trim()),
          sex: _sex,
          htn: _htn,
          dm: _dm,
          complaint: opt(_complaint),
          notes: opt(_notes),
        ));
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<AnalysisCubit, AnalysisState>(
      listener: (context, state) {
        if (state.status == AnalysisStatus.success) {
          sl<CasesCubit>().load();
          context.push(Routes.analysisResult, extra: state.ecgCase);
          setState(() {
            _images.clear();
            _htn = _dm = false;
            _code.clear();
            _age.clear();
            _complaint.clear();
            _notes.clear();
          });
          context.read<AnalysisCubit>().reset();
        } else if (state.status == AnalysisStatus.failure) {
          showSnack(context, state.error ?? 'error_generic', error: true);
        }
      },
      builder: (context, state) {
        final running = state.status == AnalysisStatus.uploading;
        return Scaffold(
          backgroundColor: Theme.of(context).colorScheme.surface,
          appBar: TitleAppBar(title: context.tr('nav_analysis'), onBack: () => context.go(Routes.home)),
          body: AbsorbPointer(
            absorbing: running,
            child: Form(
              key: _form,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                children: [
                  _UploadCard(count: _images.length, onBrowse: _pickFromFiles),
                  if (_images.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    _ImageStrip(paths: _images, onRemove: (p) => setState(() => _images.remove(p))),
                  ],
                  const SizedBox(height: 14),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: _SourceTile(icon: Icons.document_scanner_outlined, title: context.tr('camera_scan'), subtitle: context.tr('camera_scan_sub'), onTap: _pickFromCamera)),
                      const SizedBox(width: 10),
                      Expanded(child: _SourceTile(icon: Icons.folder_outlined, title: context.tr('pacs_files'), subtitle: context.tr('pacs_files_sub'), onTap: () => _comingSoon(context.tr('pacs_files')))),
                      const SizedBox(width: 10),
                      Expanded(child: _SourceTile(icon: Icons.bluetooth_audio_rounded, title: context.tr('direct_sync'), subtitle: context.tr('direct_sync_sub'), onTap: () => _comingSoon(context.tr('direct_sync')))),
                    ],
                  ),
                  const SizedBox(height: 18),
                  _OutlinedSection(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _DetailsHeader(),
                        const SizedBox(height: 18),
                        _FieldLabel(
                          context.tr('patient_code'),
                          trailing: TextButton.icon(
                            onPressed: _generateCode,
                            style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 4), visualDensity: VisualDensity.compact),
                            icon: const Icon(Icons.sync_rounded, size: 18),
                            label: Text(context.tr('auto_generate')),
                          ),
                        ),
                        AppTextField(
                          controller: _code,
                          validator: Validators.patientCode,
                          suffix: Validators.patientCode(_code.text) == null
                              ? const Icon(Icons.check_circle_rounded, color: AppColors.success)
                              : null,
                        ),
                        const SizedBox(height: 16),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: AppTextField(
                                controller: _age,
                                label: context.tr('age'),
                                hint: '56',
                                keyboardType: TextInputType.number,
                                inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(3)],
                                validator: Validators.age,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  _FieldLabel(context.tr('biological_sex')),
                                  DropdownButtonFormField<String>(
                                    initialValue: _sex,
                                    isExpanded: true,
                                    icon: const Icon(Icons.keyboard_arrow_down_rounded),
                                    items: [
                                      for (final s in ['male', 'female', 'other'])
                                        DropdownMenuItem(value: s, child: Text(context.tr('sex_$s'))),
                                    ],
                                    onChanged: (v) => setState(() => _sex = v ?? _sex),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        _FieldLabel(context.tr('medical_history')),
                        Row(
                          children: [
                            Expanded(
                              child: _ToggleTile(
                                title: context.tr('htn_full'),
                                tag: 'HTN',
                                icon: Icons.speed_rounded,
                                selected: _htn,
                                onTap: () => setState(() => _htn = !_htn),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: _ToggleTile(
                                title: context.tr('dm_full'),
                                tag: 'DM',
                                icon: Icons.bloodtype_outlined,
                                selected: _dm,
                                onTap: () => setState(() => _dm = !_dm),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        AppTextField(
                          controller: _complaint,
                          label: context.tr('complaint'),
                          hint: context.tr('complaint_hint'),
                          prefixIcon: Icons.healing_outlined,
                          textInputAction: TextInputAction.next,
                        ),
                        const SizedBox(height: 16),
                        AppTextField(
                          controller: _notes,
                          label: context.tr('clinical_notes'),
                          hint: context.tr('notes_hint'),
                          maxLines: 4,
                          textInputAction: TextInputAction.newline,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  if (running) ...[
                    LinearProgressIndicator(value: state.total == 0 ? null : state.uploaded / state.total),
                    const SizedBox(height: 8),
                    Text(
                      context.tr('uploading_images').replaceAll('{done}', '${state.uploaded}').replaceAll('{total}', '${state.total}'),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 12),
                  ],
                  AppButton(
                    label: context.tr('run_analysis'),
                    icon: Icons.favorite_border_rounded,
                    loading: running,
                    onPressed: _run,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    context.tr('ai_disclaimer'),
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Theme.of(context).hintColor),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _UploadCard extends StatelessWidget {
  const _UploadCard({required this.count, required this.onBrowse});

  final int count;
  final VoidCallback onBrowse;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final primary = Theme.of(context).colorScheme.primary;
    final ready = count > 0;
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 28, 20, 24),
      decoration: BoxDecoration(
        color: primary.withValues(alpha: 0.06),
        border: Border.all(color: primary.withValues(alpha: 0.28), width: 1.2),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        children: [
          Container(
            width: 84,
            height: 84,
            decoration: BoxDecoration(color: Theme.of(context).colorScheme.surface, shape: BoxShape.circle),
            child: Icon(ready ? Icons.check_rounded : Icons.cloud_upload_outlined, color: ready ? AppColors.success : primary, size: 38),
          ),
          const SizedBox(height: 16),
          Text(
            ready ? context.tr('images_ready').replaceAll('{n}', '$count') : context.tr('start_analysis_title'),
            textAlign: TextAlign.center,
            style: text.titleMedium?.copyWith(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 6),
          Text(
            context.tr('upload_formats'),
            textAlign: TextAlign.center,
            style: text.bodyMedium?.copyWith(color: Theme.of(context).hintColor, height: 1.4),
          ),
          const SizedBox(height: 18),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.brand,
              minimumSize: const Size(170, 50),
              shape: const StadiumBorder(),
              textStyle: text.titleSmall?.copyWith(fontWeight: FontWeight.w600),
            ),
            onPressed: onBrowse,
            child: Text(context.tr(ready ? 'add_images' : 'browse_files')),
          ),
        ],
      ),
    );
  }
}

class _ImageStrip extends StatelessWidget {
  const _ImageStrip({required this.paths, required this.onRemove});

  final List<String> paths;
  final ValueChanged<String> onRemove;

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 96,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: paths.length,
          separatorBuilder: (_, _) => const SizedBox(width: 8),
          itemBuilder: (context, i) => Stack(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.file(File(paths[i]), width: 120, height: 96, fit: BoxFit.cover),
              ),
              Positioned(
                top: 4,
                right: 4,
                child: InkWell(
                  onTap: () => onRemove(paths[i]),
                  child: const CircleAvatar(
                    radius: 12,
                    backgroundColor: Colors.black54,
                    child: Icon(Icons.close_rounded, size: 16, color: Colors.white),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
}

class _SourceTile extends StatelessWidget {
  const _SourceTile({required this.icon, required this.title, required this.subtitle, required this.onTap});

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => _OutlinedSection(
        onTap: onTap,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 16),
        child: Column(
          children: [
            Icon(icon, size: 30, color: Theme.of(context).colorScheme.primary),
            const SizedBox(height: 10),
            Text(title, textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
            const SizedBox(height: 2),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 11, color: Theme.of(context).hintColor),
            ),
          ],
        ),
      );
}

/// White card with a thin border, as in the upload screen design.
class _OutlinedSection extends StatelessWidget {
  const _OutlinedSection({required this.child, this.padding = const EdgeInsets.all(18), this.onTap});

  final Widget child;
  final EdgeInsets padding;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final radius = BorderRadius.circular(20);
    return Material(
      color: scheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: BorderSide(color: Theme.of(context).brightness == Brightness.dark ? scheme.outlineVariant : AppColors.fieldBorder),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(onTap: onTap, child: Padding(padding: padding, child: child)),
    );
  }
}

class _DetailsHeader extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Row(
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: Theme.of(context).colorScheme.primary, shape: BoxShape.circle),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            context.tr('patient_details').toUpperCase(),
            style: text.titleSmall?.copyWith(fontWeight: FontWeight.w600, letterSpacing: 0.4),
          ),
        ),
        const SizedBox(width: 8),
        Icon(Icons.verified_user_outlined, size: 14, color: Theme.of(context).hintColor),
        const SizedBox(width: 4),
        Text(context.tr('hipaa'), style: text.bodySmall?.copyWith(color: Theme.of(context).hintColor)),
      ],
    );
  }
}

class _FieldLabel extends StatelessWidget {
  const _FieldLabel(this.text, {this.trailing});

  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Row(
          children: [
            Expanded(
              child: Text(text, style: Theme.of(context).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w600)),
            ),
            ?trailing,
          ],
        ),
      );
}

/// Yes/no history item (HTN, DM): a tappable tile that turns blue when selected.
class _ToggleTile extends StatelessWidget {
  const _ToggleTile({required this.title, required this.tag, required this.icon, required this.selected, required this.onTap});

  final String title;
  final String tag;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;
    final fill = theme.inputDecorationTheme.fillColor ?? AppColors.fieldFill;
    final border = theme.brightness == Brightness.dark ? theme.colorScheme.outlineVariant : AppColors.fieldBorder;
    return Semantics(
      button: true,
      toggled: selected,
      label: '$title ($tag)',
      child: Material(
        color: selected ? primary.withValues(alpha: 0.08) : fill,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: selected ? primary : border, width: selected ? 1.4 : 1),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            child: Row(
              children: [
                Icon(icon, size: 22, color: selected ? primary : theme.hintColor),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(tag, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700, color: selected ? primary : null)),
                      Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.bodySmall?.copyWith(color: theme.hintColor)),
                    ],
                  ),
                ),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 150),
                  child: Icon(
                    selected ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                    key: ValueKey(selected),
                    size: 22,
                    color: selected ? primary : border,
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
