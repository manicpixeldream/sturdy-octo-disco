import '../models/case_file.dart';
import '../models/affidavit.dart';
import '../models/stipulation.dart';
import '../models/timing_rule.dart';
import '../models/exhibit.dart';
import '../models/witness.dart';
import '../repositories/case_repository.dart';

class MockCaseRepository implements CaseRepository, CaseMaterialsRepository {
  MockCaseRepository({
    required this._activeCase,
    required List<Exhibit> exhibits,
    required List<Witness> witnesses,
    List<Affidavit> affidavits = const [],
    List<Stipulation> stipulations = const [],
    List<TimingRule> timingRules = const [],
  }) : _exhibits = List.of(exhibits),
       _witnesses = List.unmodifiable(witnesses),
       _affidavits = List.unmodifiable(affidavits),
       _stipulations = List.unmodifiable(stipulations),
       _timingRules = List.unmodifiable(timingRules);

  CaseFile _activeCase;
  CaseFile get activeCase => _activeCase;
  int _nextExhibit = 0;
  final List<Exhibit> _exhibits;
  final List<Witness> _witnesses;
  final List<Affidavit> _affidavits;
  final List<Stipulation> _stipulations;
  final List<TimingRule> _timingRules;

  @override
  String newExhibitId(String caseId) {
    String id;
    do {
      id = 'added_exhibit_${_nextExhibit++}';
    } while (_exhibits.any((item) => item.id == id));
    return id;
  }

  @override
  Future<void> addExhibit(Exhibit exhibit) async {
    if (!_exhibits.any((item) => item.id == exhibit.id)) _exhibits.add(exhibit);
  }

  @override
  Future<void> updateExhibitLink(
    String caseId,
    String exhibitId,
    String? url,
  ) async {
    final index = _exhibits.indexWhere(
      (item) => item.id == exhibitId && item.caseId == caseId,
    );
    if (index == -1) throw StateError('Exhibit unavailable.');
    _exhibits[index] = _exhibits[index].copyWith(
      fileUrl: url,
      clearFileUrl: url == null,
    );
  }

  @override
  Future<void> updatePacketLink(String caseId, String? url) async {
    if (_activeCase.id != caseId) throw StateError('Case unavailable.');
    _activeCase = _activeCase.copyWith(
      packetUrl: url,
      clearPacketUrl: url == null,
    );
  }

  @override
  Future<CaseFile> fetchActiveCase() async => activeCase;

  @override
  Future<List<Exhibit>> fetchExhibits(String caseId) async =>
      _exhibits.where((e) => e.caseId == caseId).toList(growable: false);

  @override
  Future<List<Witness>> fetchWitnesses(String caseId) async =>
      _witnesses.where((w) => w.caseId == caseId).toList(growable: false);

  @override
  Future<List<Affidavit>> fetchAffidavits(String caseId) async =>
      _affidavits.where((a) => a.caseId == caseId).toList(growable: false);

  @override
  Future<List<Stipulation>> fetchStipulations(String caseId) async =>
      _stipulations.where((s) => s.caseId == caseId).toList(growable: false);

  @override
  Future<List<TimingRule>> fetchTimingRules(String caseId) async =>
      _timingRules.where((r) => r.caseId == caseId).toList(growable: false);
}
