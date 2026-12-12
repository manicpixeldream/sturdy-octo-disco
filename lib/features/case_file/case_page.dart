import 'package:url_launcher/url_launcher.dart';
import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/case_file_url.dart';
import '../../data/models/exhibit.dart';
import '../../state/team_controller.dart';
import 'widgets/case_material_editor.dart';
import '../../core/keys.dart';
import '../../core/widgets/load_failure.dart';
import '../../state/session_controller.dart';
import '../../core/router/routes.dart';
import '../../core/widgets/workspace_page.dart';
import '../../core/widgets/workspace_scroll_view.dart';
import '../../core/theme/spacing.dart';
import '../../data/models/case_brief.dart';
import '../../state/case_controller.dart';
import '../research/research_context.dart';
import 'widgets/affidavits_section.dart';
import 'widgets/arguments_section.dart';
import 'widgets/case_brief_section.dart';
import 'widgets/case_header_card.dart';
import 'widgets/evidence_dialog.dart';
import 'widgets/exhibits_section.dart';
import 'widgets/overview_section.dart';
import 'widgets/rules_section.dart';
import 'widgets/section_chips.dart';
import 'widgets/stipulations_section.dart';

class CasePage extends StatefulWidget {
  const CasePage({super.key, this.section, this.factId, this.argumentPhase});
  final String? argumentPhase;
  final String? section;
  final String? factId;

  @override
  State<CasePage> createState() => _CasePageState();
}

class _CasePageState extends State<CasePage> {
  CaseSection _section = CaseSection.overview;
  final Map<String, GlobalKey> _factKeys = {};
  String? _focusedFact;

  @override
  void initState() {
    super.initState();
    _section =
        CaseSection.values.where((s) => s.name == widget.section).firstOrNull ??
        CaseSection.overview;
  }

  @override
  void didUpdateWidget(CasePage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.section != oldWidget.section ||
        widget.factId != oldWidget.factId) {
      _section =
          CaseSection.values
              .where((s) => s.name == widget.section)
              .firstOrNull ??
          _section;
      _focusedFact = null;
    }
  }

  String? _sourceLabel(CaseController controller, EvidenceLink link) =>
      switch (link.kind) {
        EvidenceKind.exhibit => switch (controller.exhibitById(link.sourceId)) {
          final exhibit? => '${exhibit.label} · ${exhibit.title}',
          null => null,
        },
        EvidenceKind.affidavit => switch (controller.affidavitById(
          link.sourceId,
        )) {
          final affidavit? => 'Affidavit · ${affidavit.title}',
          null => null,
        },
      };

  void _openEvidence(CaseController controller, EvidenceLink link) {
    if (link.kind == EvidenceKind.affidavit) {
      context.push(Routes.affidavit(link.sourceId));
      return;
    }
    final title = _sourceLabel(controller, link);
    if (title == null) return;
    final body = switch (link.kind) {
      EvidenceKind.exhibit =>
        controller.exhibitById(link.sourceId)!.description,
      EvidenceKind.affidavit => controller.affidavitById(link.sourceId)!.body,
    };
    showDialog<void>(
      context: context,
      builder: (_) => EvidenceDialog(title: title, body: body),
    );
  }

  Future<void> _openFile(Uri uri) async {
    try {
      if (await launchUrl(uri, mode: LaunchMode.externalApplication)) return;
    } catch (_) {
      // Show the same feedback when the platform cannot open the link.
    }
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open the file link.')),
      );
    }
  }

  void _editMaterial({
    required String title,
    String? initialUrl,
    bool addingExhibit = false,
    required Future<void> Function(int?, String, String, String?) save,
  }) {
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => CaseMaterialEditor(
        title: title,
        initialUrl: initialUrl,
        addingExhibit: addingExhibit,
        save: save,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionController>();
    final controller = context.watch<CaseController>();
    final caseFile = controller.activeCase;
    final packetUrl = parseCaseFileUrl(caseFile?.packetUrl);
    final canEdit =
        session.sharedWorkspace &&
        controller.supportsMaterialsEditing &&
        context
                .watch<TeamController?>()
                ?.byId(session.currentTeammateId)
                ?.canAssignRoles ==
            true;
    for (final fact in controller.brief?.facts ?? []) {
      _factKeys.putIfAbsent(fact.id, () => GlobalKey());
    }
    final target = widget.factId;
    if (_section == CaseSection.brief &&
        target != null &&
        _focusedFact != target &&
        !controller.isBriefLoading &&
        (controller.brief?.facts.any((fact) => fact.id == target) ?? false)) {
      _focusedFact = target;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final targetContext = _factKeys[target]?.currentContext;
        if (mounted && targetContext != null) {
          Scrollable.ensureVisible(targetContext, alignment: 0.1);
        }
      });
    }
    return WorkspacePage(
      title: 'Case file',
      child: controller.loadFailed
          ? Center(
              child: LoadFailure(
                title: 'Could not load the case',
                onRetry: controller.load,
              ),
            )
          : caseFile == null
          ? const Center(
              child: CircularProgressIndicator(key: ValueKey('case_loading')),
            )
          : WorkspaceScrollView(
              storageKey: const PageStorageKey('case_scroll'),
              children: [
                CaseHeaderCard(
                  key: GavelKeys.caseHeader,
                  caseFile: caseFile,
                  daysUntilTrial: controller.daysUntilTrial,
                  exhibitCount: controller.exhibits.length,
                  witnessCount: controller.witnesses.length,
                  affidavitCount: controller.affidavits.length,
                ),
                if (packetUrl != null || canEdit)
                  Wrap(
                    children: [
                      if (packetUrl != null)
                        TextButton(
                          key: const ValueKey('open_case_packet'),
                          onPressed: () => _openFile(packetUrl),
                          child: const Text('Open case packet'),
                        ),
                      if (canEdit)
                        TextButton(
                          key: const ValueKey('edit_case_packet_link'),
                          onPressed: () => _editMaterial(
                            title: 'Case packet link',
                            initialUrl: caseFile.packetUrl,
                            save: (_, _, _, url) =>
                                controller.updatePacketLink(caseFile.id, url),
                          ),
                          child: Text(
                            packetUrl == null
                                ? 'Add case packet link'
                                : 'Edit case packet link',
                          ),
                        ),
                    ],
                  ),
                const SizedBox(height: Spacing.sm),
                SectionChips(
                  selected: _section,
                  onSelected: (section) => setState(() => _section = section),
                ),
                const SizedBox(height: Spacing.sm),
                Text(
                  context.watch<SessionController>().sharedWorkspace
                      ? 'Shared case materials'
                      : 'Demo case materials',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: Spacing.lg),
                KeyedSubtree(
                  key: GavelKeys.caseContent,
                  child: switch (_section) {
                    CaseSection.overview => OverviewSection(
                      caseFile: caseFile,
                      witnesses: controller.witnesses,
                    ),
                    CaseSection.brief => CaseBriefSection(
                      brief: controller.brief,
                      shared: controller.isLive,
                      factKeys: _factKeys,
                      isLoading: controller.isBriefLoading,
                      failed: controller.briefFailed,
                      onRetry: controller.loadBrief,
                      sourceLabel: (link) => _sourceLabel(controller, link),
                      onOpenEvidence: (link) => _openEvidence(controller, link),
                    ),
                    CaseSection.affidavits => AffidavitsSection(
                      affidavits: controller.affidavits,
                      witnessById: controller.witnessById,
                      onOpen: (affidavit) =>
                          context.push(Routes.affidavit(affidavit.id)),
                    ),
                    CaseSection.exhibits => ExhibitsSection(
                      exhibits: controller.exhibits,
                      onOpenFile: _openFile,
                      onAdd: canEdit
                          ? () {
                              final id = controller.newExhibitId(caseFile.id);
                              _editMaterial(
                                title: 'Add exhibit',
                                addingExhibit: true,
                                save: (number, title, description, url) =>
                                    controller.addExhibit(
                                      Exhibit(
                                        id: id,
                                        caseId: caseFile.id,
                                        number: number!,
                                        title: title,
                                        description: description,
                                        fileUrl: url,
                                      ),
                                    ),
                              );
                            }
                          : null,
                      onEditLink: canEdit
                          ? (exhibit) => _editMaterial(
                              title: 'Exhibit file link',
                              initialUrl: exhibit.fileUrl,
                              save: (_, _, _, url) =>
                                  controller.updateExhibitLink(
                                    caseFile.id,
                                    exhibit.id,
                                    url,
                                  ),
                            )
                          : null,
                      onResearch: (exhibit) => context.push(
                        Routes.research,
                        extra: ResearchContext(
                          label: '${exhibit.label} · ${exhibit.title}',
                          excerpt: exhibit.description,
                        ),
                      ),
                    ),
                    CaseSection.stipulations => StipulationsSection(
                      stipulations: controller.stipulations,
                    ),
                    CaseSection.arguments => ArgumentsSection(
                      key: ValueKey(caseFile.id),
                      caseId: caseFile.id,
                      selectedPhase: widget.argumentPhase,
                    ),
                    CaseSection.rules => RulesSection(
                      rules: controller.timingRules,
                    ),
                  },
                ),
              ],
            ),
    );
  }
}
