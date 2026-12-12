import 'package:material_ui/material_ui.dart';

import '../../../core/keys.dart';
import '../../../core/case_file_url.dart';
import '../../../core/theme/spacing.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/section_header.dart';
import '../../../data/models/exhibit.dart';

class ExhibitsSection extends StatelessWidget {
  const ExhibitsSection({
    super.key,
    required this.exhibits,
    required this.onResearch,
    this.onOpenFile,
    this.onAdd,
    this.onEditLink,
  });
  final ValueChanged<Exhibit> onResearch;
  final List<Exhibit> exhibits;
  final ValueChanged<Uri>? onOpenFile;
  final VoidCallback? onAdd;
  final ValueChanged<Exhibit>? onEditLink;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      SectionHeader(title: 'Exhibits (${exhibits.length})'),
      if (onAdd != null)
        TextButton(
          key: const ValueKey('add_exhibit'),
          onPressed: onAdd,
          child: const Text('Add exhibit'),
        ),
      for (final exhibit in exhibits)
        Padding(
          key: GavelKeys.caseRecord(exhibit.id),
          padding: const EdgeInsets.symmetric(vertical: Spacing.lg),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 64,
                child: Text(
                  exhibit.label,
                  style: Theme.of(context).textTheme.labelMedium,
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      exhibit.title,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: Spacing.xs),
                    Text(
                      exhibit.description,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    if (parseCaseFileUrl(exhibit.fileUrl) case final url?
                        when onOpenFile != null)
                      TextButton(
                        key: ValueKey('open_exhibit_file_${exhibit.id}'),
                        onPressed: () => onOpenFile!(url),
                        child: const Text('Open file'),
                      ),
                    if (onEditLink != null)
                      TextButton(
                        key: ValueKey('edit_exhibit_link_${exhibit.id}'),
                        onPressed: () => onEditLink!(exhibit),
                        child: const Text('Edit file link'),
                      ),
                    TextButton(
                      key: ValueKey('research_exhibit_${exhibit.id}'),
                      onPressed: () => onResearch(exhibit),
                      child: const Text('Research this exhibit'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      if (exhibits.isEmpty)
        const EmptyState(icon: Icons.folder_outlined, title: 'No exhibits yet'),
    ],
  );
}
