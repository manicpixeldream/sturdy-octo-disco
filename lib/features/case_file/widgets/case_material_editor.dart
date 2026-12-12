import 'package:material_ui/material_ui.dart';

import '../../../core/case_file_url.dart';

class CaseMaterialEditor extends StatefulWidget {
  const CaseMaterialEditor({
    super.key,
    required this.title,
    required this.save,
    this.initialUrl,
    this.addingExhibit = false,
  });

  final String title;
  final String? initialUrl;
  final bool addingExhibit;
  final Future<void> Function(
    int? number,
    String title,
    String description,
    String? url,
  )
  save;

  @override
  State<CaseMaterialEditor> createState() => _CaseMaterialEditorState();
}

class _CaseMaterialEditorState extends State<CaseMaterialEditor> {
  final _form = GlobalKey<FormState>();
  final _number = TextEditingController();
  final _title = TextEditingController();
  final _description = TextEditingController();
  late final _url = TextEditingController(text: widget.initialUrl);
  bool _saving = false;
  bool _failed = false;

  @override
  void dispose() {
    _number.dispose();
    _title.dispose();
    _description.dispose();
    _url.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _failed = false;
    });
    final url = _url.text.trim();
    try {
      await widget.save(
        int.tryParse(_number.text.trim()),
        _title.text.trim(),
        _description.text.trim(),
        url.isEmpty ? null : url,
      );
      if (mounted) Navigator.of(context).pop();
    } catch (_) {
      if (mounted) {
        setState(() {
          _saving = false;
          _failed = true;
        });
      }
    }
  }

  Widget _requiredField(
    String name,
    String label,
    TextEditingController controller,
    int maxLength,
  ) => TextFormField(
    key: ValueKey(name),
    controller: controller,
    enabled: !_saving,
    maxLength: maxLength,
    maxLines: name == 'exhibit_description' ? 3 : 1,
    decoration: InputDecoration(labelText: label),
    validator: (value) =>
        value!.trim().isEmpty ? 'Enter a ${label.toLowerCase()}.' : null,
  );

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_saving,
    child: AlertDialog(
      title: Text(widget.title),
      scrollable: true,
      content: Form(
        key: _form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (widget.addingExhibit) ...[
              TextFormField(
                key: const ValueKey('exhibit_number'),
                controller: _number,
                enabled: !_saving,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Number'),
                validator: (value) {
                  final text = value!.trim();
                  final number = int.tryParse(text);
                  return RegExp(r'^[0-9]{1,6}$').hasMatch(text) && number! > 0
                      ? null
                      : 'Enter a number from 1 to 999999.';
                },
              ),
              _requiredField('exhibit_title', 'Title', _title, 160),
              _requiredField(
                'exhibit_description',
                'Description',
                _description,
                4000,
              ),
            ],
            TextFormField(
              key: const ValueKey('case_material_url'),
              controller: _url,
              enabled: !_saving,
              keyboardType: TextInputType.url,
              decoration: const InputDecoration(
                labelText: 'HTTPS link (optional)',
              ),
              validator: (value) {
                final url = value!.trim();
                return url.isEmpty || parseCaseFileUrl(url) != null
                    ? null
                    : 'Enter a valid HTTPS link up to $caseFileUrlMaxLength characters.';
              },
            ),
            const SizedBox(height: 8),
            const Text('Access is controlled by the file’s sharing settings.'),
            if (_failed)
              const Text(
                'Could not save. Check your connection and team access, then retry.',
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          key: const ValueKey('cancel_case_material'),
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          key: const ValueKey('save_case_material'),
          onPressed: _saving ? null : _save,
          child: Text(
            _saving
                ? 'Saving…'
                : _failed
                ? 'Retry'
                : 'Save',
          ),
        ),
      ],
    ),
  );
}
