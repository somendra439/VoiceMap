import 'package:flutter/foundation.dart';
import '../models/voice.dart';
import '../repositories/drafts.dart';
import 'capture.dart';
import '../models/geo.dart';
import '../repositories/nearby.dart';
import '../repositories/emulator.dart';

class Library extends ChangeNotifier {
  Library(this.voices, {DraftStore? store, List<Voice>? saved, this.api})
    : capture = store == null ? null : Capture(store),
      drafts = saved ?? [],
      index = SampleIndex(voices) {
    _refresh();
  }
  final EmulatorApi? api;
  final SampleIndex index;
  List<Voice> submissions = [], _remote = [];
  bool connected = false,
      loadingMine = false,
      loadingArea = false,
      _closed = false;
  bool mineFailed = false, areaFailed = false;
  int _revision = 0;
  String? sending, failedId;
  double progress = 0;
  final sent = <String, String>{};

  void _emit() {
    if (!_closed) notifyListeners();
  }

  Future<void> discover() async {
    final revision = ++_revision;
    connected = true;
    loadingArea = true;
    areaFailed = false;
    _emit();
    try {
      final result = await api!.list(area: center);
      if (_closed || revision != _revision) return;
      _remote = result;
      _refresh();
    } catch (_) {
      if (revision == _revision) areaFailed = true;
    } finally {
      if (revision == _revision) {
        loadingArea = false;
        _emit();
      }
    }
  }

  Future<void> loadMine() async {
    if (loadingMine) return;
    loadingMine = true;
    mineFailed = false;
    _emit();
    try {
      submissions = await api!.list();
    } catch (_) {
      mineFailed = true;
    } finally {
      loadingMine = false;
      _emit();
    }
  }

  Future<void> submit(Voice draft, String category) async {
    if (sending != null) return;
    sending = draft.id;
    failedId = null;
    progress = 0;
    _emit();
    try {
      final id = await api!.submit(draft, center, category, (value) {
        progress = value;
        _emit();
      });
      sent[draft.id] = id;
      if (!_closed) await loadMine();
    } catch (_) {
      failedId = draft.id;
    } finally {
      sending = null;
      _emit();
    }
  }

  Future<void> deleteSubmission(Voice v) async {
    await api!.delete(v.id);
    submissions.removeWhere((item) => item.id == v.id);
    sent.removeWhere((_, id) => id == v.id);
    _remote.removeWhere((item) => item.id == v.id);
    _refresh();
    _emit();
  }

  Area center = Area.sample;
  int cameraRequest = 0;
  late List<Voice> nearby;
  void _refresh() {
    nearby = (_remote.isEmpty ? index : SampleIndex([...voices, ..._remote]))
        .search(
          center,
          category: const [null, 'Story', 'Place', 'Thought'][filter],
        );
  }

  void move(Area point, {bool recenter = false}) {
    if (!recenter && point == center) return;
    if (recenter) cameraRequest++;
    final changed = point != center;
    center = point;
    if (changed) {
      _remote = [];
      if (connected) discover();
    }
    _refresh();
    if (!nearby.any((v) => v.id == _selected)) _selected = null;
    notifyListeners();
  }

  final Capture? capture;
  final List<Voice> drafts;
  Future<void> remove(Voice v) async {
    if (!drafts.contains(v) || capture == null) return;
    await capture!.store.delete(v);
    drafts.remove(v);
    notifyListeners();
  }

  @override
  void dispose() {
    _closed = true;
    api?.close();
    capture?.dispose();
    super.dispose();
  }

  final List<Voice> voices;
  static const categories = ['Nearby', 'Stories', 'Places', 'Thoughts'];
  int tab = 0, filter = 0;
  bool showMine = true;
  String? _selected;
  List<Voice> get mine =>
      showMine ? voices.where((v) => v.status != null).toList() : [];
  Voice? get selected =>
      nearby.where((v) => v.id == _selected).firstOrNull ?? nearby.firstOrNull;
  void select(Voice v) {
    if (nearby.contains(v)) {
      _selected = v.id;
      notifyListeners();
    }
  }

  void changeFilter(int i) {
    filter = i;
    _refresh();
    _selected = null;
    notifyListeners();
  }

  void navigate(int i) {
    tab = i;
    notifyListeners();
  }

  void toggleMine() {
    showMine = !showMine;
    notifyListeners();
  }

  void reset() {
    tab = filter = 0;
    center = Area.sample;
    _revision++;
    connected = false;
    loadingArea = false;
    areaFailed = false;
    _remote = [];
    cameraRequest++;
    _refresh();
    showMine = true;
    _selected = null;
    notifyListeners();
  }
}
