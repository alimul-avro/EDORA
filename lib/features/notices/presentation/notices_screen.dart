import '../../../core/utils/formatters.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/providers.dart';
import '../../../core/repositories.dart';
import '../../../core/security/permissions.dart';
import '../../../core/services/pdf/pdf_service.dart';
import '../../../core/theme/edora_colors.dart';
import '../../../core/utils/app_exceptions.dart';
import '../../../shared/models/system.dart';
import '../../../shared/widgets/edora_form_dialog.dart';
import '../../../shared/widgets/module_page.dart';
import '../../../shared/widgets/primitives.dart';
import '../../authentication/presentation/auth_providers.dart';

class NoticesScreen extends ConsumerStatefulWidget {
  const NoticesScreen({super.key});

  @override
  ConsumerState<NoticesScreen> createState() => _NoticesScreenState();
}

class _NoticesScreenState extends ConsumerState<NoticesScreen> {
  late Future<List<Notice>> _future = _load();

  Future<List<Notice>> _load() => ref.read(noticesRepositoryProvider).list();

  void _reload() => setState(() {
        _future = _load();
      });

  @override
  Widget build(BuildContext context) {
    ref.listen(dataRevisionProvider, (_, __) => _reload());
    final actor = ref.watch(authControllerProvider);
    final canManage = actor?.can(Perm.noticesManage) ?? false;
    return ModulePage(
      title: context.tr('notices.title'),
      subtitle: context.tr('notices.subtitle'),
      actions: <Widget>[
        if (canManage)
          EdoraPrimaryButton(
            label: context.tr('notices.new'),
            icon: Icons.campaign_outlined,
            onPressed: () => _openForm(actor),
          ),
      ],
      scrollable: false,
      child: FutureBuilder<List<Notice>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.isFirstLoad) return const LoadingState();
          if (snapshot.hasError) return ErrorState(message: describeError(context, snapshot.error!), onRetry: _reload);
          final notices = snapshot.data ?? const <Notice>[];
          if (notices.isEmpty) return EmptyState(title: context.tr('notices.empty'), icon: Icons.campaign_outlined);
          return ListView(
            children: <Widget>[
              for (final notice in notices)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: PanelCard(
                    title: notice.title,
                    actions: <Widget>[
                      if (notice.isPinned)
                        const Icon(Icons.push_pin_outlined, size: 15, color: EdoraColors.warning),
                      StatusBadge(status: notice.isExpired ? 'closed' : 'published', dense: true),
                      IconButton(
                        tooltip: context.tr('notices.print'),
                        icon: const Icon(Icons.print_outlined, size: 16),
                        onPressed: () async {
                          final service = PdfService(ref.read(settingsProvider));
                          final bytes = await service.noticePdf(notice);
                          await service.printDocument(bytes: bytes, name: 'notice-${notice.id}');
                        },
                      ),
                      if (canManage)
                        IconButton(
                          tooltip: context.tr('action.edit'),
                          icon: const Icon(Icons.edit_outlined, size: 16),
                          onPressed: () => _openForm(actor, notice: notice),
                        ),
                    ],
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          '${context.tr('audience.${notice.audience}')} · ${context.tr('label.publishDate')} '
                          '${context.fmt.date(notice.publishDate)}',
                          style: Theme.of(context).textTheme.labelSmall?.copyWith(color: context.tokens.mutedText),
                        ),
                        const SizedBox(height: 8),
                        Text(notice.body, style: Theme.of(context).textTheme.bodyMedium),
                      ],
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _openForm(AuthContext? actor, {Notice? notice}) async {
    if (actor == null) return;
    final saved = await showEdoraForm(
      context,
      title: notice == null ? context.tr('notices.new') : context.tr('action.edit'),
      fields: <FormFieldSpec>[
        FormFieldSpec(key: 'title', label: context.tr('label.title'), type: FieldType.text, required: true),
        FormFieldSpec(key: 'body', label: context.tr('label.body'), type: FieldType.multiline, required: true, maxLines: 6, fullWidth: true),
        FormFieldSpec(
          key: 'audience',
          label: context.tr('label.audience'),
          type: FieldType.dropdown,
          initialValue: notice?.audience ?? NoticeAudiences.all,
          options: <FormOption>[
            for (final audience in NoticeAudiences.values)
              FormOption(value: audience, label: context.tr('audience.$audience')),
          ],
        ),
        FormFieldSpec(key: 'category', label: context.tr('notices.category'), type: FieldType.text, initialValue: notice?.category ?? 'general'),
        FormFieldSpec(key: 'publish', label: context.tr('label.publishDate'), type: FieldType.date, initialValue: notice?.publishDate ?? DateTime.now()),
        FormFieldSpec(key: 'expiry', label: context.tr('label.expiryDate'), type: FieldType.date, initialValue: notice?.expiryDate),
        FormFieldSpec(key: 'pinned', label: context.tr('label.pinned'), type: FieldType.switchField, initialValue: notice?.isPinned ?? false),
      ],
      onSubmit: (values) async {
        try {
          final repository = ref.read(noticesRepositoryProvider);
          if (notice == null) {
            await repository.create(
              actor,
              title: values['title'] as String? ?? '',
              body: values['body'] as String? ?? '',
              category: values['category'] as String? ?? 'general',
              audience: values['audience'] as String? ?? NoticeAudiences.all,
              publishDate: values['publish'] as DateTime?,
              expiryDate: values['expiry'] as DateTime?,
              isPinned: values['pinned'] == true,
            );
          } else {
            await repository.update(
              actor,
              notice.id,
              title: values['title'] as String? ?? '',
              body: values['body'] as String? ?? '',
              category: values['category'] as String? ?? 'general',
              audience: values['audience'] as String? ?? NoticeAudiences.all,
              publishDate: values['publish'] as DateTime? ?? DateTime.now(),
              expiryDate: values['expiry'] as DateTime?,
              isPinned: values['pinned'] == true,
            );
          }
          return null;
        } on AppException catch (error) {
          return error.messageKey;
        }
      },
    );
    if (saved) _reload();
  }
}
