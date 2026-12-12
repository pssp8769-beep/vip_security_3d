import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'vip_places_data.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const VipSecurity3DApp());
}

class VipSecurity3DApp extends StatelessWidget {
  const VipSecurity3DApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'VIP Security 3D',
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark().copyWith(
        scaffoldBackgroundColor: const Color(0xFF0A1120),
      ),
      home: const Vip3DMapScreen(),
    );
  }
}

class Vip3DMapScreen extends StatefulWidget {
  const Vip3DMapScreen({super.key});

  @override
  State<Vip3DMapScreen> createState() => _Vip3DMapScreenState();
}

class _Vip3DMapScreenState extends State<Vip3DMapScreen> {
  final MapController _mapController = MapController();
  final TextEditingController _searchCtrl = TextEditingController();
  final Distance _geoCalc = const Distance();

  static const String _firebaseDbUrl = "https://commando28-default-rtdb.firebaseio.com";
  late final String _unitId;

  LatLng _currentGps = const LatLng(6.9271, 79.8612);
  double _currentHeading = 0.0;
  double _currentSpeedMps = 0.0;
  bool _autoFollow = true;

  bool _backgroundRunOn = true;
  bool _teamTrackingOn = true;
  bool _routeLineOn = true;
  bool _satelliteMode = true;
  bool _sinhalaRoadsOn = true;

  List<LatLng> _fullRoute = [];
  List<LatLng> _traveledRoute = [];
  List<LatLng> _remainingRoute = [];
  LatLng? _destinationPoint;
  String _destinationTitle = "";
  double _remainingMeters = 0.0;
  int _remainingMinutes = 0;

  List<VipCategory> _categories = VipPlacesData.getCategories();
  List<VipPlace> _searchMatches = [];
  Map<String, LatLng> _teamUnits = {};

  String _selectedChannel = "PNG_16";
  final List<String> _channels = ["PNG_16", "VIP_01", "ESCORT_A", "COMMAND", "TACTICAL_01"];
  bool _isTransmitting = false;
  String _radioStatus = "🟢 සවන් දෙමින් සිටී (Standby)";
  final AudioRecorder _audioRecorder = AudioRecorder();
  final AudioPlayer _audioPlayer = AudioPlayer();
  int _lastPlayedAudioTs = DateTime.now().millisecondsSinceEpoch;

  StreamSubscription<Position>? _gpsSub;
  Timer? _syncTimer;

  @override
  void initState() {
    super.initState();
    _unitId = "UNIT-${100 + Random().nextInt(899)}";
    _initGpsTracking();
    _startFirebaseSyncLoop();
  }

  @override
  void dispose() {
    _gpsSub?.cancel();
    _syncTimer?.cancel();
    _audioRecorder.dispose();
    _audioPlayer.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _initGpsTracking() async {
    LocationPermission perm = await Geolocator.checkPermission();
    if (perm == LocationPermission.denied) {
      perm = await Geolocator.requestPermission();
    }
    if (perm == LocationPermission.deniedForever) return;

    _gpsSub = Geolocator.getPositionStream(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.bestForNavigation,
        distanceFilter: 1,
      ),
    ).listen((Position pos) {
      if (!mounted) return;
      setState(() {
        _currentGps = LatLng(pos.latitude, pos.longitude);
        _currentSpeedMps = pos.speed;
        if (pos.heading > 0 && pos.speed > 1.0) {
          _currentHeading = pos.heading;
        }
        if (_fullRoute.isNotEmpty) {
          _recalculateDualColorProgress();
        }
      });

      if (_autoFollow) {
        _mapController.move(_currentGps, _mapController.camera.zoom);
      }
    });
  }

  void _startFirebaseSyncLoop() {
    _syncTimer = Timer.periodic(const Duration(milliseconds: 1800), (_) async {
      try {
        if (_teamTrackingOn) {
          await http.put(
            Uri.parse("$_firebaseDbUrl/vip_live_team/$_selectedChannel/$_unitId.json"),
            body: jsonEncode({
              "lat": _currentGps.latitude,
              "lng": _currentGps.longitude,
              "updated": DateTime.now().millisecondsSinceEpoch,
            }),
          );

          final teamRes = await http.get(Uri.parse("$_firebaseDbUrl/vip_live_team/$_selectedChannel.json"));
          if (teamRes.statusCode == 200 && teamRes.body != "null") {
            final Map<String, dynamic> data = jsonDecode(teamRes.body);
            final Map<String, LatLng> loaded = {};
            data.forEach((key, val) {
              if (key != _unitId && val is Map && val["lat"] != null && val["lng"] != null) {
                loaded[key] = LatLng((val["lat"] as num).toDouble(), (val["lng"] as num).toDouble());
              }
            });
            if (mounted) setState(() => _teamUnits = loaded);
          }
        } else if (_teamUnits.isNotEmpty) {
          if (mounted) setState(() => _teamUnits = {});
        }

        final radioRes = await http.get(Uri.parse("$_firebaseDbUrl/vip_trunking_radio/$_selectedChannel.json"));
        if (radioRes.statusCode == 200 && radioRes.body != "null") {
          final Map<String, dynamic> rData = jsonDecode(radioRes.body);
          final int ts = (rData["timestamp"] ?? 0) as int;
          final String sender = (rData["sender"] ?? "") as String;
          final String? b64 = rData["audioBase64"] as String?;
          if (sender != _unitId && ts > _lastPlayedAudioTs && b64 != null && b64.isNotEmpty) {
            _lastPlayedAudioTs = ts;
            setState(() => _radioStatus = "🔊 ලැබෙමින් පවතී: $sender");
            final cleanB64 = b64.contains(",") ? b64.split(",").last : b64;
            final bytes = base64Decode(cleanB64);
            final dir = await getTemporaryDirectory();
            final file = File("${dir.path}/rx_$ts.m4a");
            await file.writeAsBytes(bytes);
            await _audioPlayer.play(DeviceFileSource(file.path));
            _audioPlayer.onPlayerComplete.first.then((_) {
              if (mounted) setState(() => _radioStatus = "🟢 සවන් දෙමින් සිටී (Standby)");
            });
          }
        }
      } catch (_) {}
    });
  }

  Future<void> _start3dAutoRoute(LatLng dest, String title) async {
    setState(() {
      _routeLineOn = true;
      _destinationPoint = dest;
      _destinationTitle = title;
      _autoFollow = true;
      _searchMatches = [];
    });
    FocusScope.of(context).unfocus();

    List<LatLng> pts = [];
    try {
      final url = Uri.parse(
        "https://router.project-osrm.org/route/v1/driving/"
        "${_currentGps.longitude},${_currentGps.latitude};"
        "${dest.longitude},${dest.latitude}?overview=full&geometries=geojson",
      );
      final res = await http.get(url).timeout(const Duration(seconds: 6));
      if (res.statusCode == 200) {
        final json = jsonDecode(res.body);
        final List coords = json["routes"][0]["geometry"]["coordinates"];
        pts = coords.map((c) => LatLng((c[1] as num).toDouble(), (c[0] as num).toDouble())).toList();
      }
    } catch (_) {}

    if (pts.isEmpty) {
      pts = [_currentGps, dest];
    }

    setState(() {
      _fullRoute = pts;
      _recalculateDualColorProgress();
    });
    _mapController.move(_currentGps, 16.0);
  }

  void _recalculateDualColorProgress() {
    if (_fullRoute.isEmpty) return;

    int closestIdx = 0;
    double minDist = double.infinity;
    for (int i = 0; i < _fullRoute.length; i++) {
      final d = _geoCalc.as(LengthUnit.Meter, _currentGps, _fullRoute[i]);
      if (d < minDist) {
        minDist = d;
        closestIdx = i;
      }
    }

    _traveledRoute = [..._fullRoute.sublist(0, closestIdx + 1), _currentGps];
    _remainingRoute = [_currentGps, ..._fullRoute.sublist(closestIdx + 1)];

    double meters = 0.0;
    for (int i = 0; i < _remainingRoute.length - 1; i++) {
      meters += _geoCalc.as(LengthUnit.Meter, _remainingRoute[i], _remainingRoute[i + 1]);
    }

    final double spd = (_currentSpeedMps > 2.5) ? _currentSpeedMps : 10.5;
    _remainingMeters = meters;
    _remainingMinutes = meters < 35 ? 0 : ((meters / spd) / 60.0).ceil();
  }

  Future<void> _saveCurrentRoute() async {
    if (_fullRoute.isEmpty) return;
    final prefs = await SharedPreferences.getInstance();
    final List<String> list = prefs.getStringList("vip_3d_routes") ?? [];
    final encoded = jsonEncode({
      "name": _destinationTitle,
      "pts": _fullRoute.map((p) => [p.latitude, p.longitude]).toList(),
    });
    list.add(encoded);
    await prefs.setStringList("vip_3d_routes", list);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("✅ 3D මාර්ගය සේව් කරන ලදී!"), duration: Duration(seconds: 2)),
      );
    }
  }

  Future<void> _openSavedRoutesDialog() async {
    final prefs = await SharedPreferences.getInstance();
    final List<String> list = prefs.getStringList("vip_3d_routes") ?? [];
    if (list.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("සේව් කළ මාර්ග කිසිවක් නොමැත")),
        );
      }
      return;
    }

    if (!mounted) return;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF0B1D36),
        title: const Text("📂 සේව් කළ 3D මාර්ග", style: TextStyle(color: Color(0xFF00E5FF))),
        content: SizedBox(
          width: double.maxFinite,
          child: ListView.builder(
            shrinkWrap: true,
            itemCount: list.length,
            itemBuilder: (_, idx) {
              final item = jsonDecode(list[idx]);
              return ListTile(
                title: Text("🧭 ${item["name"]}", style: const TextStyle(color: Colors.white)),
                onTap: () {
                  Navigator.pop(ctx);
                  final List rawPts = item["pts"];
                  final loaded = rawPts.map((p) => LatLng((p[0] as num).toDouble(), (p[1] as num).toDouble())).toList();
                  setState(() {
                    _routeLineOn = true;
                    _fullRoute = loaded;
                    _destinationPoint = loaded.last;
                    _destinationTitle = item["name"];
                    _recalculateDualColorProgress();
                  });
                },
              );
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () async {
              await prefs.remove("vip_3d_routes");
              _clearActiveRoute();
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text("🗑️ සියල්ල ඩිලිට් කරන්න", style: TextStyle(color: Colors.redAccent)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text("වසන්න"),
          ),
        ],
      ),
    );
  }

  void _clearActiveRoute() {
    setState(() {
      _fullRoute = [];
      _traveledRoute = [];
      _remainingRoute = [];
      _destinationPoint = null;
      _destinationTitle = "";
    });
  }

  Future<void> _startPtt() async {
    try {
      if (await _audioRecorder.hasPermission()) {
        final dir = await getTemporaryDirectory();
        final path = "${dir.path}/tx_${DateTime.now().millisecondsSinceEpoch}.m4a";
        await _audioRecorder.start(const RecordConfig(encoder: AudioEncoder.aacLc), path: path);
        setState(() {
          _isTransmitting = true;
          _radioStatus = "🔴 සම්ප්‍රේෂණය වෙමින් පවතී (TX)...";
        });
      }
    } catch (_) {}
  }

  Future<void> _stopPtt() async {
    if (!_isTransmitting) return;
    try {
      final path = await _audioRecorder.stop();
      setState(() {
        _isTransmitting = false;
        _radioStatus = "🟢 සවන් දෙමින් සිටී (Standby)";
      });
      if (path != null) {
        final bytes = await File(path).readAsBytes();
        final b64 = "data:audio/mp4;base64,${base64Encode(bytes)}";
        await http.put(
          Uri.parse("$_firebaseDbUrl/vip_trunking_radio/$_selectedChannel.json"),
          body: jsonEncode({
            "sender": _unitId,
            "audioBase64": b64,
            "timestamp": DateTime.now().millisecondsSinceEpoch,
          }),
        );
      }
    } catch (_) {
      setState(() => _isTransmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final enabledCatIds = _categories.where((c) => c.enabled).map((c) => c.id).toSet();
    final visiblePlaces = VipPlacesData.allPlaces.where((p) => enabledCatIds.contains(p.categoryId)).toList();

    return Scaffold(
      body: Stack(
        children: [
          FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCenter: _currentGps,
              initialZoom: 15.0,
              onPositionChanged: (_, hasGesture) {
                if (hasGesture) _autoFollow = false;
              },
              onLongPress: (_, latLng) {
                _start3dAutoRoute(
                  latLng,
                  "VIP ලක්ෂ්‍යය (${latLng.latitude.toStringAsFixed(4)}, ${latLng.longitude.toStringAsFixed(4)})",
                );
              },
            ),
            children: [
              TileLayer(
                urlTemplate: _satelliteMode
                    ? "https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}"
                    : "https://tile.openstreetmap.org/{z}/{x}/{y}.png",
                userAgentPackageName: "com.vipbook.vip_security_3d",
              ),
              if (_satelliteMode && _sinhalaRoadsOn)
                TileLayer(
                  urlTemplate: "https://mt1.google.com/vt/lyrs=h&hl=si&x={x}&y={y}&z={z}",
                  userAgentPackageName: "com.vipbook.vip_security_3d",
                ),

              if (_routeLineOn)
                PolylineLayer(
                  polylines: [
                    if (_traveledRoute.length >= 2)
                      Polyline(
                        points: _traveledRoute,
                        strokeWidth: 9.0,
                        color: const Color(0xFF00E676),
                        borderStrokeWidth: 3.0,
                        borderColor: const Color(0xFF003314),
                      ),
                    if (_remainingRoute.length >= 2)
                      Polyline(
                        points: _remainingRoute,
                        strokeWidth: 10.0,
                        color: const Color(0xFF00E5FF),
                        borderStrokeWidth: 3.5,
                        borderColor: const Color(0xFF002B49),
                      ),
                  ],
                ),

              MarkerLayer(
                markers: [
                  ...visiblePlaces.map((place) {
                    final cat = _categories.firstWhere((c) => c.id == place.categoryId);
                    return Marker(
                      point: LatLng(place.lat, place.lng),
                      width: 170,
                      height: 36,
                      child: GestureDetector(
                        onTap: () => _start3dAutoRoute(LatLng(place.lat, place.lng), place.sinhalaName),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: Color(cat.colorHex).withOpacity(0.92),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: Colors.white, width: 1.2),
                            boxShadow: const [BoxShadow(color: Colors.black87, blurRadius: 5, offset: Offset(0, 3))],
                          ),
                          child: Center(
                            child: Text(
                              place.sinhalaName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(color: Colors.white, fontSize: 10.5, fontWeight: FontWeight.bold),
                            ),
                          ),
                        ),
                      ),
                    );
                  }),

                  ..._teamUnits.entries.map((entry) => Marker(
                        point: entry.value,
                        width: 110,
                        height: 34,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: const Color(0xFF00695C),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: const Color(0xFF69F0AE), width: 1.5),
                          ),
                          child: Center(
                            child: Text("🚓 ${entry.key}", style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                          ),
                        ),
                      )),

                  if (_destinationPoint != null && _routeLineOn)
                    Marker(
                      point: _destinationPoint!,
                      width: 54,
                      height: 64,
                      child: const Icon(Icons.location_on, color: Color(0xFFFF1744), size: 48, shadows: [
                        Shadow(color: Color(0xFF00E5FF), blurRadius: 16),
                      ]),
                    ),

                  Marker(
                    point: _currentGps,
                    width: 56,
                    height: 56,
                    child: Transform.rotate(
                      angle: _currentHeading * (pi / 180),
                      child: Container(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: const Color(0xFF00E5FF).withOpacity(0.22),
                          border: Border.all(color: const Color(0xFF00E5FF), width: 2.5),
                          boxShadow: const [BoxShadow(color: Colors.black87, blurRadius: 8)],
                        ),
                        child: const Icon(Icons.navigation, color: Colors.white, size: 32),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),

          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Container(
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(colors: [Color(0xF00F223E), Color(0xF5071122)]),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: const Color(0xFF00E5FF), width: 1.5),
                            boxShadow: const [BoxShadow(color: Colors.black87, blurRadius: 10)],
                          ),
                          child: TextField(
                            controller: _searchCtrl,
                            style: const TextStyle(color: Colors.white, fontSize: 14.5, fontWeight: FontWeight.w600),
                            decoration: const InputDecoration(
                              hintText: "සිංහලෙන් VIP ස්ථානය සොයන්න",
                              hintStyle: TextStyle(color: Color(0xFF90CAF9)),
                              prefixIcon: Icon(Icons.search, color: Color(0xFF00E5FF)),
                              border: InputBorder.none,
                              contentPadding: EdgeInsets.symmetric(vertical: 14),
                            ),
                            onChanged: (q) {
                              final query = q.trim().toLowerCase();
                              setState(() {
                                _searchMatches = query.isEmpty
                                    ? []
                                    : VipPlacesData.allPlaces
                                        .where((p) => p.sinhalaName.toLowerCase().contains(query))
                                        .toList();
                              });
                            },
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      GestureDetector(
                        onTap: _openSettingsSheet,
                        child: Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(colors: [Color(0xFFFF9100), Color(0xFFE65100)]),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: Colors.white70),
                            boxShadow: const [BoxShadow(color: Colors.black87, blurRadius: 8)],
                          ),
                          child: const Icon(Icons.build, color: Colors.white),
                        ),
                      ),
                    ],
                  ),
                  if (_searchMatches.isNotEmpty)
                    Container(
                      margin: const EdgeInsets.only(top: 6),
                      constraints: const BoxConstraints(maxHeight: 220),
                      decoration: BoxDecoration(
                        color: const Color(0xF5081529),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: const Color(0xFF00E5FF)),
                      ),
                      child: ListView.builder(
                        shrinkWrap: true,
                        itemCount: _searchMatches.length,
                        itemBuilder: (_, idx) {
                          final place = _searchMatches[idx];
                          return ListTile(
                            dense: true,
                            title: Text("📍 ${place.sinhalaName}", style: const TextStyle(color: Colors.white)),
                            onTap: () {
                              _searchCtrl.text = place.sinhalaName;
                              _start3dAutoRoute(LatLng(place.lat, place.lng), place.sinhalaName);
                            },
                          );
                        },
                      ),
                    ),
                ],
              ),
            ),
          ),

          Positioned(
            right: 14,
            bottom: 125,
            child: GestureDetector(
              onTap: _openRadioSheet,
              child: Column(
                children: [
                  Container(
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(colors: [Color(0xFFFF9100), Color(0xFFD84315)]),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: Colors.white, width: 1.5),
                      boxShadow: const [BoxShadow(color: Colors.black87, blurRadius: 10)],
                    ),
                    child: const Icon(Icons.mic, color: Colors.white, size: 28),
                  ),
                  const SizedBox(height: 4),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: const Color(0xEE050D1A),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFF00E676)),
                    ),
                    child: Text(
                      _selectedChannel,
                      style: const TextStyle(color: Color(0xFF00E676), fontSize: 10.5, fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
            ),
          ),

          if (_fullRoute.isNotEmpty && _routeLineOn)
            Positioned(
              left: 12,
              right: 12,
              bottom: 18,
              child: SafeArea(
                top: false,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(colors: [Color(0xF20B1D36), Color(0xF6050D1A)]),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: const Color(0xFF00E5FF), width: 1.8),
                    boxShadow: const [BoxShadow(color: Colors.black, blurRadius: 14, offset: Offset(0, 4))],
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              "📍 $_destinationTitle",
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(color: Color(0xFF80DEEA), fontSize: 12.5, fontWeight: FontWeight.bold),
                            ),
                          ),
                          _pillButton("💾 සේව්", const Color(0xFF00C853), _saveCurrentRoute),
                          const SizedBox(width: 6),
                          _pillButton("📂", const Color(0xFF0288D1), _openSavedRoutesDialog),
                          const SizedBox(width: 6),
                          _pillButton("🗑️ ඩිලිට්", const Color(0xFFFF1744), _clearActiveRoute),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            _remainingMeters >= 1000
                                ? "📏 ඉතිරි දුර: ${(_remainingMeters / 1000).toStringAsFixed(2)} කි.මී."
                                : "📏 ඉතිරි දුර: ${_remainingMeters.round()} මී.",
                            style: const TextStyle(color: Color(0xFF00E5FF), fontSize: 13.5, fontWeight: FontWeight.bold),
                          ),
                          Text(
                            _remainingMinutes <= 0
                                ? "✅ ගමනාන්තයට ළඟා විය!"
                                : "⏱️ ඉතිරි කාලය: $_remainingMinutes මි.",
                            style: const TextStyle(color: Color(0xFF69F0AE), fontSize: 13.5, fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _pillButton(String label, Color color, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.white54),
        ),
        child: Text(label, style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold)),
      ),
    );
  }

  void _openRadioSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF081426),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (_) => StatefulBuilder(
        builder: (ctx, setModalState) => Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text("📡 VIP TRUNKING RADIO (Android + iPhone)",
                  style: TextStyle(color: Color(0xFFFFB74D), fontWeight: FontWeight.bold, fontSize: 15)),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                value: _selectedChannel,
                dropdownColor: const Color(0xFF0B1D36),
                decoration: const InputDecoration(border: OutlineInputBorder()),
                items: _channels.map((c) => DropdownMenuItem(value: c, child: Text("CHANNEL: $c"))).toList(),
                onChanged: (val) {
                  if (val != null) {
                    setState(() => _selectedChannel = val);
                    setModalState(() {});
                  }
                },
              ),
              const SizedBox(height: 12),
              Text(_radioStatus, style: const TextStyle(color: Color(0xFF69F0AE), fontSize: 13.5)),
              const SizedBox(height: 16),
              GestureDetector(
                onTapDown: (_) async {
                  await _startPtt();
                  setModalState(() {});
                },
                onTapUp: (_) async {
                  await _stopPtt();
                  setModalState(() {});
                },
                onTapCancel: () async {
                  await _stopPtt();
                  setModalState(() {});
                },
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 20),
                  decoration: BoxDecoration(
                    color: _isTransmitting ? Colors.red : const Color(0xFFFF6D00),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: Colors.white, width: 2),
                  ),
                  child: const Center(
                    child: Text("🎙️ ඔබාගෙන කතා කරන්න (PTT)",
                        style: TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.bold)),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _openSettingsSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF0A1120),
      builder: (_) => StatefulBuilder(
        builder: (ctx, setModalState) => SafeArea(
          child: SizedBox(
            height: MediaQuery.of(context).size.height * 0.92,
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 16, 18, 8),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Expanded(
                        child: Text(
                          "VIP 3D සිතියම් පාලන\nපුවරුව",
                          style: TextStyle(
                            color: Color(0xFFFFD54F),
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                            height: 1.2,
                          ),
                        ),
                      ),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFFC62828),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                        ),
                        onPressed: () => Navigator.pop(ctx),
                        child: const Text("වසන්න", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                      ),
                    ],
                  ),
                ),

                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                    children: [
                      const Padding(
                        padding: EdgeInsets.only(bottom: 6),
                        child: Text(
                          "ප්‍රධාන පද්ධති පාලනය",
                          style: TextStyle(color: Color(0xFF29B6F6), fontSize: 15, fontWeight: FontWeight.bold),
                        ),
                      ),
                      _styledSwitchTile(
                        "සම්පූර්ණ පද්ධතිය Background Run (ON / OFF)",
                        const Color(0xFFFFCA28),
                        _backgroundRunOn,
                        (v) {
                          setState(() => _backgroundRunOn = v);
                          setModalState(() {});
                        },
                      ),
                      _styledSwitchTile(
                        "සියලු සාමාජිකයින් සජීවී Tracking (ON / OFF)",
                        const Color(0xFF81D4FA),
                        _teamTrackingOn,
                        (v) {
                          setState(() => _teamTrackingOn = v);
                          setModalState(() {});
                        },
                      ),
                      _styledSwitchTile(
                        "ගමන් මාර්ග රේඛාව Route (ON / OFF)",
                        const Color(0xFF81D4FA),
                        _routeLineOn,
                        (v) {
                          setState(() => _routeLineOn = v);
                          setModalState(() {});
                        },
                      ),
                      _styledSwitchTile(
                        "සැටලයිට් සිතියම Satellite View (ON / OFF)",
                        const Color(0xFF81D4FA),
                        _satelliteMode,
                        (v) {
                          setState(() => _satelliteMode = v);
                          setModalState(() {});
                        },
                      ),
                      _styledSwitchTile(
                        "සිංහල පාරවල් සහ නගර නම් (ON / OFF)",
                        const Color(0xFFFFD54F),
                        _sinhalaRoadsOn,
                        (v) {
                          setState(() => _sinhalaRoadsOn = v);
                          setModalState(() {});
                        },
                      ),

                      const Padding(
                        padding: EdgeInsets.only(top: 14, bottom: 8),
                        child: Text(
                          "VIP ස්ථාන කාණ්ඩ 11 (වර්ණ සහ සිංහල නම්)",
                          style: TextStyle(color: Color(0xFFFFD54F), fontSize: 15, fontWeight: FontWeight.bold),
                        ),
                      ),

                      ..._categories.map((cat) => _styledSwitchTile(
                            cat.title,
                            Color(cat.colorHex),
                            cat.enabled,
                            (v) {
                              setState(() => cat.enabled = v);
                              setModalState(() {});
                            },
                          )),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _styledSwitchTile(String title, Color textColor, bool value, ValueChanged<bool> onChanged) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: TextStyle(color: textColor, fontSize: 15.5, fontWeight: FontWeight.w500),
            ),
          ),
          Switch(
            value: value,
            activeColor: const Color(0xFF80CBC4),
            activeTrackColor: const Color(0xFF26A69A).withOpacity(0.55),
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}