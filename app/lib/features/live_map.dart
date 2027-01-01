import 'dart:async';
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:mapbox_maps_flutter/mapbox_maps_flutter.dart' as mb;
import '../core/design.dart';
import '../models/geo.dart';
import '../models/voice.dart';
import 'library.dart';

const _token = String.fromEnvironment('MAPBOX_ACCESS_TOKEN');
bool publicToken(String value) =>
    RegExp(r'^pk\.[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+$').hasMatch(value);

enum MapMode { demo, loading, live, failed }

class MapSession extends ChangeNotifier {
  MapSession({String token = _token}) : configured = publicToken(token);
  final bool configured;
  MapMode mode = MapMode.demo;
  Timer? _timeout;
  bool _closed = false;
  void begin({void Function()? initialize}) {
    if (!configured || _closed || mode == MapMode.loading) return;
    mode = MapMode.loading;
    try {
      if (initialize != null) {
        initialize();
      } else {
        mb.MapboxOptions.setAccessToken(_token);
      }
      _timeout = Timer(const Duration(seconds: 20), fail);
      notifyListeners();
    } catch (_) {
      fail();
    }
  }

  void loaded() {
    if (_closed || mode != MapMode.loading) return;
    _timeout?.cancel();
    mode = MapMode.live;
    notifyListeners();
  }

  void fail() {
    if (_closed || mode == MapMode.failed) return;
    _timeout?.cancel();
    mode = MapMode.failed;
    notifyListeners();
  }

  @override
  void dispose() {
    _closed = true;
    _timeout?.cancel();
    super.dispose();
  }
}

mb.Point _point(Area a) =>
    mb.Point(coordinates: mb.Position(a.longitude, a.latitude));

class LiveMap extends StatefulWidget {
  const LiveMap(this.vm, this.session, {super.key});
  final Library vm;
  final MapSession session;
  @override
  State<LiveMap> createState() => _LiveMapState();
}

class _LiveMapState extends State<LiveMap> {
  mb.MapboxMap? _map;
  mb.PointAnnotationManager? _manager;
  mb.Cancelable? _taps;
  Timer? _debounce;
  final _pins = <String, mb.PointAnnotation>{};
  final _selected = <String, bool>{};
  late final _initial = mb.CameraViewportState(
    center: _point(widget.vm.center),
    zoom: 11.25,
  );
  late int _request;
  bool _syncing = false, _dirty = false;
  int _event = 0;

  @override
  void initState() {
    super.initState();
    _request = widget.vm.cameraRequest;
    widget.vm.addListener(_changed);
  }

  @override
  void dispose() {
    widget.vm.removeListener(_changed);
    _debounce?.cancel();
    _taps?.cancel();
    // MapWidget owns the platform controller and annotation managers.
    super.dispose();
  }

  Future<void> _created(mb.MapboxMap controller) async {
    _map = controller;
    try {
      final manager = await controller.annotations
          .createPointAnnotationManager();
      if (!mounted) return;
      _manager = manager;
      _taps = manager.tapEvents(
        onTap: (pin) {
          if (!mounted) return;
          for (final v in widget.vm.nearby) {
            if (_pins[v.id]?.id == pin.id) {
              widget.vm.select(v);
              break;
            }
          }
        },
      );
      _changed();
    } catch (_) {
      if (mounted) widget.session.fail();
    }
  }

  void _cameraChanged() {
    if (!mounted || _map == null) return;
    final event = ++_event;
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () async {
      try {
        final camera = await _map?.getCameraState();
        if (!mounted ||
            camera == null ||
            event != _event ||
            widget.session.mode == MapMode.failed) {
          return;
        }
        final point = camera.center.coordinates;
        widget.vm.move(
          Area.fromDegrees(point.lat.toDouble(), (point.lng + 180) % 360 - 180),
        );
      } catch (_) {
        if (mounted) widget.session.fail();
      }
    });
  }

  void _changed() {
    if (_map == null || widget.session.mode == MapMode.failed) return;
    if (_request != widget.vm.cameraRequest) {
      _request = widget.vm.cameraRequest;
      _event++;
      _debounce?.cancel();
      _map!
          .setCamera(
            mb.CameraOptions(center: _point(widget.vm.center), zoom: 11.25),
          )
          .catchError((Object _) {
            if (mounted) widget.session.fail();
          });
    }
    if (_manager == null) return;
    _dirty = true;
    if (!_syncing) unawaited(_sync());
  }

  // One writer for SDK handles, including taps during an async camera update.
  Future<void> _sync() async {
    _syncing = true;
    final manager = _manager!;
    try {
      while (mounted && _dirty) {
        _dirty = false;
        final voices = widget.vm.nearby;
        final chosen = widget.vm.selected;
        for (final id in _pins.keys.toList()) {
          if (!mounted) return;
          if (!voices.any((v) => v.id == id)) {
            await manager.delete(_pins.remove(id)!);
            _selected.remove(id);
          }
        }
        for (final v in voices) {
          if (!mounted) return;
          final selected = chosen == v;
          if (_selected[v.id] == selected) continue;
          final bytes = await _icon(v, selected);
          if (!mounted) return;
          final pin = _pins[v.id];
          if (pin == null) {
            _pins[v.id] = await manager.create(
              mb.PointAnnotationOptions(
                geometry: _point(v.area!),
                image: bytes,
                iconSize: .5,
              ),
            );
          } else {
            pin.image = bytes;
            await manager.update(pin);
          }
          _selected[v.id] = selected;
        }
      }
    } catch (_) {
      if (mounted) widget.session.fail();
    } finally {
      _syncing = false;
    }
  }

  Future<Uint8List> _icon(Voice voice, bool selected) async {
    final picture = ui.PictureRecorder();
    final canvas = Canvas(picture)..scale(2);
    final pill = RRect.fromRectAndRadius(
      const Rect.fromLTWH(2, 2, 56, 32),
      const Radius.circular(16),
    );
    canvas.drawRRect(pill, Paint()..color = mint);
    if (selected) {
      canvas.drawRRect(
        pill,
        Paint()
          ..color = paper
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
    }
    final label = TextPainter(
      text: TextSpan(
        text: voice.time,
        style: type(13, weight: bold, color: ink),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    label.paint(canvas, Offset(30 - label.width / 2, 18 - label.height / 2));
    label.dispose();
    final drawing = picture.endRecording();
    final image = await drawing.toImage(120, 72);
    drawing.dispose();
    try {
      return (await image.toByteData(
        format: ui.ImageByteFormat.png,
      ))!.buffer.asUint8List();
    } finally {
      image.dispose();
    }
  }

  @override
  Widget build(BuildContext context) => mb.MapWidget(
    styleUri: mb.MapboxStyles.DARK,
    viewport: _initial,
    gestureRecognizers: {
      Factory<OneSequenceGestureRecognizer>(() => EagerGestureRecognizer()),
    },
    onMapCreated: _created,
    onMapLoadedListener: (_) => widget.session.loaded(),
    onCameraChangeListener: (_) => _cameraChanged(),
    onMapLoadErrorListener: (error) {
      if (widget.session.mode == MapMode.loading ||
          error.type == mb.MapLoadErrorType.STYLE ||
          error.type == mb.MapLoadErrorType.SOURCE) {
        widget.session.fail();
      }
    },
  );
}
