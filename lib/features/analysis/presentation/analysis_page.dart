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
  void dispose() {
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
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(child: _SourceTile(icon: Icons.photo_camera_outlined, title: context.tr('camera_scan'), subtitle: context.tr('camera_scan_sub'), onTap: _pickFromCamera)),
                      const SizedBox(width: 8),
                      Expanded(child: _SourceTile(icon: Icons.folder_shared_outlined, title: context.tr('pacs_files'), subtitle: context.tr('pacs_files_sub'), onTap: () => _comingSoon(context.tr('pacs_files')))),
                      const SizedBox(width: 8),
                      Expanded(child: _SourceTile(icon: Icons.sync_rounded, title: context.tr('direct_sync'), subtitle: context.tr('direct_sync_sub'), onTap: () => _comingSoon(context.tr('direct_sync')))),
                    ],
                  ),
                  const SizedBox(height: 20),
                  SectionHeader(title: context.tr('patient_details')),
                  const SizedBox(height: 8),
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        AppTextField(
                          controller: _code,
                          label: context.tr('patient_code'),
                          validator: Validators.patientCode,
                          suffix: TextButton(onPressed: _generateCode, child: Text(context.tr('auto_generate'))),
                        ),
                        const SizedBox(height: 12),
                        AppTextField(
                          controller: _age,
                          label: context.tr('age'),
                          keyboardType: TextInputType.number,
                          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                          validator: Validators.age,
                        ),
                        const SizedBox(height: 12),
                        Text(context.tr('biological_sex'), style: Theme.of(context).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w600)),
                        const SizedBox(height: 8),
                        SegmentedButton<String>(
                          segments: [
                            for (final s in ['male', 'female', 'other'])
                              ButtonSegment(value: s, label: Text(context.tr('sex_$s'))),
                          ],
                          selected: {_sex},
                          onSelectionChanged: (v) => setState(() => _sex = v.first),
                        ),
                        const SizedBox(height: 12),
                        SwitchListTile.adaptive(
                          contentPadding: EdgeInsets.zero,
                          title: Text(context.tr('htn')),
                          value: _htn,
                          onChanged: (v) => setState(() => _htn = v),
                        ),
                        SwitchListTile.adaptive(
                          contentPadding: EdgeInsets.zero,
                          title: Text(context.tr('dm')),
                          value: _dm,
                          onChanged: (v) => setState(() => _dm = v),
                        ),
                        const SizedBox(height: 8),
                        AppTextField(
                          controller: _complaint,
                          label: context.tr('complaint'),
                          hint: context.tr('complaint_hint'),
                          maxLines: 2,
                          textInputAction: TextInputAction.newline,
                        ),
                        const SizedBox(height: 12),
                        AppTextField(
                          controller: _notes,
                          label: context.tr('clinical_notes'),
                          hint: context.tr('notes_hint'),
                          maxLines: 3,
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
                    icon: Icons.auto_awesome_rounded,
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
    final ready = count > 0;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: AppColors.gradient,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        children: [
          Icon(ready ? Icons.check_circle_rounded : Icons.cloud_upload_outlined, color: Colors.white, size: 48),
          const SizedBox(height: 8),
          Text(
            ready ? context.tr('images_ready').replaceAll('{n}', '$count') : context.tr('start_analysis_title'),
            textAlign: TextAlign.center,
            style: text.titleMedium?.copyWith(color: Colors.white, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 4),
          Text(
            context.tr('upload_formats'),
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: text.bodySmall?.copyWith(color: Colors.white70),
          ),
          const SizedBox(height: 12),
          FilledButton.tonal(
            style: FilledButton.styleFrom(minimumSize: const Size(160, 44)),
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
  Widget build(BuildContext context) => AppCard(
        onTap: onTap,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
        child: Column(
          children: [
            Icon(icon, color: Theme.of(context).colorScheme.primary),
            const SizedBox(height: 6),
            Text(title, textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12)),
            Text(subtitle, textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 10)),
          ],
        ),
      );
}
