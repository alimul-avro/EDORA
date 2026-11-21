import 'package:flutter/material.dart';

import '../../core/localization/app_localizations.dart';
import '../../core/theme/edora_colors.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/validators.dart';

enum FieldType { text, number, amount, integer, multiline, date, dropdown, switchField, multiSelect }

class FormOption {
  const FormOption({required this.value, required this.label});

  final Object value;
  final String label;
}

/// Declarative field description. Every form in EDORA is built from these, so
/// validation, bilingual labels, keyboard types and layout exist once.
class FormFieldSpec {
  const FormFieldSpec({
    required this.key,
    required this.label,
    required this.type,
    this.hint,
    this.validator,
    this.options = const <FormOption>[],
    this.required = false,
    this.maxLines = 3,
    this.fullWidth = false,
    this.enabled = true,
    this.helper,
    this.initialValue,
  });

  final String key;
  final String label;
  final FieldType type;
  final String? hint;
  final String? Function(String? value)? validator;
  final List<FormOption> options;
  final bool required;
  final int maxLines;
  final bool fullWidth;
  final bool enabled;
  final String? helper;
  final Object? initialValue;
}

/// Modal form sheet with a responsive two-column layout on desktop.
class EdoraFormDialog extends StatefulWidget {
  const EdoraFormDialog({
    super.key,
    required this.title,
    required this.fields,
    required this.onSubmit,
    this.submitLabel,
    this.initialValues = const <String, Object?>{},
    this.description,
    this.width = 720,
  });

  final String title;
  final String? description;
  final List<FormFieldSpec> fields;
  final Map<String, Object?> initialValues;

  /// Returns null on success, or a localization key to display.
  final Future<String?> Function(Map<String, Object?> values) onSubmit;
  final String? submitLabel;
  final double width;

  @override
  State<EdoraFormDialog> createState() => _EdoraFormDialogState();
}

class _EdoraFormDialogState extends State<EdoraFormDialog> {
  final _formKey = GlobalKey<FormState>();
  final Map<String, TextEditingController> _controllers = <String, TextEditingController>{};
  final Map<String, Object?> _values = <String, Object?>{};
  final Map<String, DateTime?> _dates = <String, DateTime?>{};
  final Map<String, List<int>> _multi = <String, List<int>>{};
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    for (final field in widget.fields) {
      final initial = widget.initialValues[field.key] ?? field.initialValue;
      if (field.type == FieldType.date) {
        _dates[field.key] = initial is DateTime
            ? initial
            : (initial == null ? null : Formatters.tryParseDate(initial as String?));
      } else if (field.type == FieldType.multiSelect) {
        final raw = initial;
        _multi[field.key] = raw is List ? raw.map((e) => e as int).toList() : <int>[];
      } else if (field.type == FieldType.text ||
          field.type == FieldType.number ||
          field.type == FieldType.amount ||
          field.type == FieldType.integer ||
          field.type == FieldType.multiline) {
        _controllers[field.key] = TextEditingController(text: initial?.toString() ?? '');
      } else {
        _values[field.key] = initial;
      }
    }
  }

  @override
  void dispose() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final result = <String, Object?>{};
    for (final field in widget.fields) {
      switch (field.type) {
        case FieldType.text:
        case FieldType.multiline:
          final text = _controllers[field.key]!.text.trim();
          result[field.key] = text.isEmpty ? null : text;
        case FieldType.number:
        case FieldType.amount:
          result[field.key] = Validators.parseAmount(_controllers[field.key]!.text);
        case FieldType.integer:
          result[field.key] = Validators.parseInt(_controllers[field.key]!.text);
        case FieldType.date:
          result[field.key] = _dates[field.key];
        case FieldType.dropdown:
        case FieldType.switchField:
          result[field.key] = _values[field.key];
        case FieldType.multiSelect:
          result[field.key] = _multi[field.key] ?? <int>[];
      }
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final error = await widget.onSubmit(result);
      if (!mounted) return;
      if (error == null) {
        Navigator.of(context).pop(true);
      } else {
        setState(() {
          _error = context.tr(error);
          _busy = false;
        });
      }
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _error = context.tr(error is String ? error : 'error.unknown');
        _busy = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final wide = MediaQuery.sizeOf(context).width > widget.width + 80;
    return Dialog(
      insetPadding: const EdgeInsets.all(20),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: widget.width, maxHeight: MediaQuery.sizeOf(context).height * 0.88),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 12, 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(widget.title, style: Theme.of(context).textTheme.titleLarge),
                        if (widget.description != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 3),
                            child: Text(
                              widget.description!,
                              style: Theme.of(context).textTheme.bodySmall?.copyWith(color: tokens.mutedText),
                            ),
                          ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: _busy ? null : () => Navigator.of(context).pop(false),
                    icon: const Icon(Icons.close, size: 18),
                    tooltip: context.tr('action.close'),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
                child: Form(
                  key: _formKey,
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final columns = wide && constraints.maxWidth > 520 ? 2 : 1;
                      final items = <Widget>[
                        for (final field in widget.fields)
                          if (columns == 1 || field.fullWidth || field.type == FieldType.multiline)
                            SizedBox(width: double.infinity, child: _buildField(field))
                          else
                            SizedBox(
                              width: (constraints.maxWidth - 14) / 2,
                              child: _buildField(field),
                            ),
                      ];
                      return Wrap(spacing: 14, runSpacing: 12, children: items);
                    },
                  ),
                ),
              ),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
                child: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: EdoraColors.error.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    children: <Widget>[
                      const Icon(Icons.error_outline, color: EdoraColors.error, size: 18),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _error!,
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(color: EdoraColors.error),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: <Widget>[
                  TextButton(
                    onPressed: _busy ? null : () => Navigator.of(context).pop(false),
                    child: Text(context.tr('action.cancel')),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: _busy ? null : _submit,
                    child: _busy
                        ? const SizedBox(height: 16, width: 16, child: CircularProgressIndicator(strokeWidth: 2))
                        : Text(widget.submitLabel ?? context.tr('action.save')),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildField(FormFieldSpec field) {
    final label = field.required ? '${field.label} *' : field.label;
    switch (field.type) {
      case FieldType.multiline:
        return TextFormField(
          controller: _controllers[field.key],
          minLines: 2,
          maxLines: field.maxLines,
          enabled: field.enabled,
          decoration: InputDecoration(labelText: label, hintText: field.hint, helperText: field.helper, alignLabelWithHint: true),
          validator: _validatorFor(field),
        );
      case FieldType.text:
      case FieldType.number:
      case FieldType.amount:
      case FieldType.integer:
        final keyboard = field.type == FieldType.text ? TextInputType.text : TextInputType.number;
        return TextFormField(
          controller: _controllers[field.key],
          enabled: field.enabled,
          keyboardType: keyboard,
          decoration: InputDecoration(
            labelText: label,
            hintText: field.hint,
            helperText: field.helper,
            prefixText: field.type == FieldType.amount ? '৳ ' : null,
          ),
          validator: _validatorFor(field),
        );
      case FieldType.date:
        final value = _dates[field.key];
        return InkWell(
          onTap: field.enabled ? () async {
            final picked = await showDatePicker(
              context: context,
              initialDate: value ?? DateTime.now(),
              firstDate: DateTime(1950),
              lastDate: DateTime(2100),
            );
            if (picked != null) setState(() => _dates[field.key] = picked);
          } : null,
          child: InputDecorator(
            decoration: InputDecoration(
              labelText: label,
              helperText: field.helper,
              suffixIcon: const Icon(Icons.calendar_today_outlined, size: 16),
            ),
            child: Text(
              value == null ? (context.tr('action.select')) : context.fmt.date(value),
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: value == null ? context.tokens.mutedText : null,
                  ),
            ),
          ),
        );
      case FieldType.dropdown:
        final current = _values[field.key];
        final hasCurrent = field.options.any((option) => option.value == current);
        return DropdownButtonFormField<Object?>(
          initialValue: hasCurrent ? current : null,
          isExpanded: true,
          decoration: InputDecoration(labelText: label, helperText: field.helper),
          items: <DropdownMenuItem<Object?>>[
            for (final option in field.options)
              DropdownMenuItem<Object?>(value: option.value, child: Text(option.label, overflow: TextOverflow.ellipsis)),
          ],
          onChanged: field.enabled ? (value) => setState(() => _values[field.key] = value) : null,
          validator: (value) => field.required && value == null ? context.tr('validation.required') : null,
        );
      case FieldType.switchField:
        final value = _values[field.key] == true;
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          decoration: BoxDecoration(
            border: Border.all(color: context.tokens.border),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            children: <Widget>[
              Expanded(child: Text(label, style: Theme.of(context).textTheme.bodyMedium)),
              Switch(value: value, onChanged: field.enabled ? (v) => setState(() => _values[field.key] = v) : null),
            ],
          ),
        );
      case FieldType.multiSelect:
        final selected = _multi[field.key] ?? <int>[];
        return InputDecorator(
          decoration: InputDecoration(labelText: label, helperText: field.helper),
          child: Wrap(
            spacing: 6,
            runSpacing: 6,
            children: <Widget>[
              for (final option in field.options)
                FilterChip(
                  label: Text(option.label),
                  selected: selected.contains(option.value),
                  onSelected: field.enabled
                      ? (value) => setState(() {
                            final id = option.value as int;
                            if (value) {
                              selected.add(id);
                            } else {
                              selected.remove(id);
                            }
                            _multi[field.key] = selected;
                          })
                      : null,
                ),
            ],
          ),
        );
    }
  }

  String? Function(String?)? _validatorFor(FormFieldSpec field) {
    return (value) {
      if (field.type == FieldType.amount) {
        if (value == null || value.trim().isEmpty) {
          return field.required ? context.tr('validation.required') : null;
        }
        return _translate(Validators.amount(value, allowZero: !field.required));
      }
      if (field.type == FieldType.number || field.type == FieldType.integer) {
        if (value == null || value.trim().isEmpty) {
          return field.required ? context.tr('validation.required') : null;
        }
        return _translate(field.type == FieldType.integer ? Validators.integer(value) : Validators.decimal(value));
      }
      if (field.required && (value == null || value.trim().isEmpty)) {
        return context.tr('validation.required');
      }
      if (field.validator != null) return _translate(field.validator!(value));
      return null;
    };
  }

  String? _translate(String? key) => key == null ? null : context.tr(key);
}

/// Opens a form dialog. Returns true when the record was saved.
Future<bool> showEdoraForm(
  BuildContext context, {
  required String title,
  required List<FormFieldSpec> fields,
  required Future<String?> Function(Map<String, Object?> values) onSubmit,
  Map<String, Object?> initialValues = const <String, Object?>{},
  String? description,
  String? submitLabel,
  double width = 720,
}) async {
  final result = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (dialogContext) => EdoraFormDialog(
      title: title,
      description: description,
      fields: fields,
      initialValues: initialValues,
      onSubmit: onSubmit,
      submitLabel: submitLabel,
      width: width,
    ),
  );
  return result ?? false;
}
