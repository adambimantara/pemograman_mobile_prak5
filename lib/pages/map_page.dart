// Langkah 5 — Halaman Peta
// - _getPosition() mengikuti alur izin yang disarankan geolocator:
//   cek GPS aktif, cek izin, minta izin, lalu baca lokasi.
// - RichAttributionWidget menampilkan kredit "OpenStreetMap contributors"
//   yang WAJIB dicantumkan saat memakai peta OpenStreetMap.
// - Server tile OpenStreetMap hanya untuk belajar (pemakaian ringan),
//   bukan untuk aplikasi produksi.
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import '../models/location_model.dart';
import '../services/api_service.dart';

class _CategoryStyle {
  final String label;
  final IconData icon;
  final Color color;

  const _CategoryStyle({
    required this.label,
    required this.icon,
    required this.color,
  });
}

class MapPage extends StatefulWidget {
  const MapPage({super.key});

  @override
  State<MapPage> createState() => _MapPageState();
}

class _MapPageState extends State<MapPage> {
  final ApiService _apiService = ApiService();
  final MapController _mapController = MapController();

  // Koordinat Universitas Ahmad Dahlan Kampus 4 Yogyakarta
  static const LatLng _initialCenter = LatLng(-7.8330, 110.3830);

  static const List<_CategoryStyle> _categories = [
    _CategoryStyle(
      label: 'Nasi & Warung',
      icon: Icons.rice_bowl_rounded,
      color: Color(0xFFE65100),
    ),
    _CategoryStyle(
      label: 'Kafe & Minuman',
      icon: Icons.local_cafe_rounded,
      color: Color(0xFF6D4C41),
    ),
    _CategoryStyle(
      label: 'Bakso & Mie',
      icon: Icons.ramen_dining_rounded,
      color: Color(0xFFD32F2F),
    ),
    _CategoryStyle(
      label: 'Jajanan',
      icon: Icons.bakery_dining_rounded,
      color: Color(0xFFF59E0B),
    ),
    _CategoryStyle(
      label: 'Umum',
      icon: Icons.restaurant_rounded,
      color: Color(0xFF0D9488),
    ),
  ];

  List<LocationModel> _locations = [];
  bool _isLoading = false;
  bool _isLocating = false;
  bool _isPicking = false;
  LatLng? _pickedPoint;

  @override
  void initState() {
    super.initState();
    _fetchLocations();
  }

  _CategoryStyle _styleForCategory(String category) {
    for (final item in _categories) {
      if (item.label.toLowerCase() == category.trim().toLowerCase()) {
        return item;
      }
    }
    return _categories.last; // Default: Umum
  }

  void _showMessage(String text, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(text),
          backgroundColor: isError ? Colors.red.shade700 : null,
        ),
      );
  }

  Widget _buildDragHandle() {
    return Center(
      child: Container(
        width: 40,
        height: 4,
        margin: const EdgeInsets.only(bottom: 16),
        decoration: BoxDecoration(
          color: Colors.grey.shade300,
          borderRadius: BorderRadius.circular(999),
        ),
      ),
    );
  }

  Future<void> _fetchLocations() async {
    if (_isLoading) return;
    setState(() => _isLoading = true);
    try {
      final data = await _apiService.getLocations();
      if (!mounted) return;
      setState(() => _locations = data);
    } catch (e) {
      if (!mounted) return;
      _showMessage('Gagal memuat lokasi: $e', isError: true);
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  // Alur izin GPS yang disarankan geolocator
  Future<Position?> _getPosition() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      _showMessage('Aktifkan GPS terlebih dahulu.', isError: true);
      return null;
    }
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied) {
      _showMessage('Izin lokasi ditolak.', isError: true);
      return null;
    }
    if (permission == LocationPermission.deniedForever) {
      _showMessage(
        'Izin lokasi diblokir. Buka pengaturan aplikasi.',
        isError: true,
      );
      await Geolocator.openAppSettings();
      return null;
    }
    return Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(accuracy: LocationAccuracy.high),
    );
  }

  Future<void> _moveToMyLocation() async {
    if (_isLocating) return;
    setState(() => _isLocating = true);
    try {
      final position = await _getPosition();
      if (position == null || !mounted) return;
      final myPoint = LatLng(position.latitude, position.longitude);
      _mapController.move(myPoint, 16);
      if (_isPicking) {
        setState(() => _pickedPoint = myPoint);
      }
    } catch (e) {
      if (!mounted) return;
      _showMessage('Gagal membaca lokasi GPS: $e', isError: true);
    } finally {
      if (mounted) {
        setState(() => _isLocating = false);
      }
    }
  }

  Future<void> _addRecommendation() async {
    final method = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildDragHandle(),
                Text(
                  'Tambah Rekomendasi',
                  style: Theme.of(sheetContext).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Pilih metode untuk menentukan titik tempat makan:',
                  style: Theme.of(sheetContext).textTheme.bodyMedium?.copyWith(
                        color: Colors.grey.shade700,
                      ),
                ),
                const SizedBox(height: 16),
                Card(
                  elevation: 0,
                  color: const Color(0xFFFFF7ED),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: BorderSide(color: Colors.orange.shade200),
                  ),
                  child: ListTile(
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 6,
                    ),
                    leading: CircleAvatar(
                      backgroundColor:
                          Theme.of(sheetContext).colorScheme.primary,
                      foregroundColor: Colors.white,
                      child: const Icon(Icons.my_location_rounded),
                    ),
                    title: const Text(
                      'Gunakan GPS',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: const Text(
                      'Ambil titik koordinat dari lokasi perangkat saat ini',
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => Navigator.pop(sheetContext, 'gps'),
                  ),
                ),
                const SizedBox(height: 10),
                Card(
                  elevation: 0,
                  color: const Color(0xFFFFFBEB),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: BorderSide(color: Colors.amber.shade300),
                  ),
                  child: ListTile(
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 6,
                    ),
                    leading: CircleAvatar(
                      backgroundColor: Colors.amber.shade800,
                      foregroundColor: Colors.white,
                      child: const Icon(Icons.add_location_alt_rounded),
                    ),
                    title: const Text(
                      'Pilih di Peta',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: const Text(
                      'Ketuk langsung lokasi tempat makan di atas peta',
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => Navigator.pop(sheetContext, 'pick'),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );

    if (!mounted || method == null) return;

    if (method == 'gps') {
      setState(() => _isLocating = true);
      try {
        final position = await _getPosition();
        if (position == null || !mounted) return;
        await _showAddLocationSheet(
          LatLng(position.latitude, position.longitude),
        );
      } finally {
        if (mounted) {
          setState(() => _isLocating = false);
        }
      }
    } else if (method == 'pick') {
      setState(() {
        _isPicking = true;
        _pickedPoint = _mapController.camera.center;
      });
    }
  }

  Future<void> _showAddLocationSheet(LatLng point) async {
    final nameController = TextEditingController();
    final descController = TextEditingController();
    String selectedCategory = _categories.first.label;
    String? nameError;
    bool isSubmitting = false;

    try {
      final saved = await showModalBottomSheet<bool>(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.white,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        builder: (sheetContext) {
          return StatefulBuilder(
            builder: (context, setSheetState) {
              return Padding(
                padding: EdgeInsets.only(
                  bottom: MediaQuery.of(sheetContext).viewInsets.bottom,
                ),
                child: SafeArea(
                  top: false,
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildDragHandle(),
                        Row(
                          children: [
                            CircleAvatar(
                              radius: 20,
                              backgroundColor: Colors.orange.shade100,
                              foregroundColor:
                                  Theme.of(context).colorScheme.primary,
                              child: const Icon(Icons.restaurant_menu_rounded),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Rekomendasi Kuliner',
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleLarge
                                        ?.copyWith(fontWeight: FontWeight.w700),
                                  ),
                                  Text(
                                    '${point.latitude.toStringAsFixed(5)}, ${point.longitude.toStringAsFixed(5)}',
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodySmall
                                        ?.copyWith(color: Colors.grey.shade600),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 18),
                        TextField(
                          controller: nameController,
                          autofocus: true,
                          textInputAction: TextInputAction.next,
                          onChanged: (_) {
                            if (nameError != null) {
                              setSheetState(() => nameError = null);
                            }
                          },
                          decoration: InputDecoration(
                            labelText: 'Nama Tempat / Menu',
                            hintText: 'Misal: Nasi Goreng Pak Kumis',
                            prefixIcon: const Icon(Icons.storefront_rounded),
                            errorText: nameError,
                          ),
                        ),
                        const SizedBox(height: 14),
                        TextField(
                          controller: descController,
                          minLines: 2,
                          maxLines: 3,
                          textInputAction: TextInputAction.newline,
                          decoration: const InputDecoration(
                            labelText: 'Deskripsi',
                            hintText:
                                'Menu andalan, kisaran harga, atau jam buka',
                            prefixIcon: Icon(Icons.notes_rounded),
                            alignLabelWithHint: true,
                          ),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'Kategori Makanan',
                          style:
                              Theme.of(context).textTheme.titleSmall?.copyWith(
                                    fontWeight: FontWeight.w600,
                                  ),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: _categories.map((cat) {
                            final isSelected = selectedCategory == cat.label;
                            return ChoiceChip(
                              selected: isSelected,
                              showCheckmark: false,
                              avatar: Icon(
                                cat.icon,
                                size: 18,
                                color: isSelected ? Colors.white : cat.color,
                              ),
                              label: Text(cat.label),
                              selectedColor: cat.color,
                              backgroundColor:
                                  cat.color.withValues(alpha: 0.08),
                              side: BorderSide(
                                color: isSelected
                                    ? cat.color
                                    : cat.color.withValues(alpha: 0.25),
                              ),
                              labelStyle: TextStyle(
                                color: isSelected
                                    ? Colors.white
                                    : Colors.grey.shade900,
                                fontWeight: isSelected
                                    ? FontWeight.w600
                                    : FontWeight.w500,
                              ),
                              onSelected: isSubmitting
                                  ? null
                                  : (_) {
                                      setSheetState(
                                        () => selectedCategory = cat.label,
                                      );
                                    },
                            );
                          }).toList(),
                        ),
                        const SizedBox(height: 22),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton(
                                onPressed: isSubmitting
                                    ? null
                                    : () => Navigator.pop(sheetContext, false),
                                style: OutlinedButton.styleFrom(
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 14),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                ),
                                child: const Text('Batal'),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              flex: 2,
                              child: FilledButton.icon(
                                onPressed: isSubmitting
                                    ? null
                                    : () async {
                                        final name = nameController.text.trim();
                                        final desc = descController.text.trim();
                                        if (name.isEmpty) {
                                          setSheetState(() {
                                            nameError =
                                                'Nama tempat wajib diisi.';
                                          });
                                          return;
                                        }
                                        setSheetState(
                                          () => isSubmitting = true,
                                        );
                                        try {
                                          final ok =
                                              await _apiService.addLocation(
                                            LocationModel(
                                              id: '',
                                              name: name,
                                              description: desc,
                                              latitude: point.latitude,
                                              longitude: point.longitude,
                                              category: selectedCategory,
                                            ),
                                          );
                                          if (!sheetContext.mounted) return;
                                          if (ok) {
                                            Navigator.pop(sheetContext, true);
                                          } else {
                                            setSheetState(
                                              () => isSubmitting = false,
                                            );
                                            _showMessage(
                                              'Gagal menyimpan data.',
                                              isError: true,
                                            );
                                          }
                                        } catch (e) {
                                          if (!sheetContext.mounted) return;
                                          setSheetState(
                                            () => isSubmitting = false,
                                          );
                                          _showMessage(
                                            'Gagal menyimpan data: $e',
                                            isError: true,
                                          );
                                        }
                                      },
                                style: FilledButton.styleFrom(
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 14),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                ),
                                icon: isSubmitting
                                    ? const SizedBox(
                                        width: 18,
                                        height: 18,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: Colors.white,
                                        ),
                                      )
                                    : const Icon(Icons.save_rounded),
                                label: Text(
                                  isSubmitting ? 'Menyimpan...' : 'Simpan',
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          );
        },
      );

      if (saved == true && mounted) {
        await _fetchLocations();
        _mapController.move(point, 16);
        _showMessage('Rekomendasi berhasil disimpan!');
      }
    } finally {
      nameController.dispose();
      descController.dispose();
    }
  }

  Future<void> _showLocationDetail(LocationModel loc) async {
    final style = _styleForCategory(loc.category);
    final hasDesc = loc.description.trim().isNotEmpty;

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildDragHandle(),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: style.color.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(style.icon, size: 16, color: style.color),
                      const SizedBox(width: 6),
                      Text(
                        loc.category,
                        style: TextStyle(
                          color: style.color,
                          fontWeight: FontWeight.w600,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  loc.name,
                  style: Theme.of(sheetContext).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
                const SizedBox(height: 10),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFF7ED),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: Colors.orange.shade100),
                  ),
                  child: Text(
                    hasDesc ? loc.description.trim() : 'Belum ada deskripsi.',
                    style: Theme.of(sheetContext).textTheme.bodyMedium?.copyWith(
                          color: hasDesc
                              ? Colors.grey.shade900
                              : Colors.grey.shade600,
                          fontStyle:
                              hasDesc ? FontStyle.normal : FontStyle.italic,
                          height: 1.45,
                        ),
                  ),
                ),
                const SizedBox(height: 14),
                Chip(
                  avatar: Icon(
                    Icons.place_rounded,
                    size: 16,
                    color: style.color,
                  ),
                  label: Text(
                    '${loc.latitude.toStringAsFixed(5)}, ${loc.longitude.toStringAsFixed(5)}',
                    style: const TextStyle(fontSize: 12),
                  ),
                  backgroundColor: Colors.grey.shade100,
                  side: BorderSide.none,
                  visualDensity: VisualDensity.compact,
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () => Navigator.pop(sheetContext),
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: const Text('Tutup'),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Marker _buildMarker(LocationModel loc) {
    final style = _styleForCategory(loc.category);

    return Marker(
      point: LatLng(loc.latitude, loc.longitude),
      width: 120,
      height: 76,
      child: GestureDetector(
        onTap: () => _showLocationDetail(loc),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: style.color,
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 2.5),
                boxShadow: const [
                  BoxShadow(
                    color: Colors.black26,
                    blurRadius: 6,
                    offset: Offset(0, 3),
                  ),
                ],
              ),
              child: Icon(style.icon, color: Colors.white, size: 20),
            ),
            const SizedBox(height: 4),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: style.color.withValues(alpha: 0.35)),
                boxShadow: const [
                  BoxShadow(
                    color: Colors.black26,
                    blurRadius: 4,
                    offset: Offset(0, 2),
                  ),
                ],
              ),
              child: Text(
                loc.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  color: Colors.grey.shade900,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPickingBanner() {
    final point = _pickedPoint;
    return Positioned(
      top: 12,
      left: 16,
      right: 16,
      child: Material(
        elevation: 4,
        borderRadius: BorderRadius.circular(16),
        color: Colors.white,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.deepOrange.shade200),
          ),
          child: Row(
            children: [
              CircleAvatar(
                radius: 18,
                backgroundColor: Colors.deepOrange.shade50,
                foregroundColor: Colors.deepOrange.shade700,
                child: const Icon(Icons.touch_app_rounded, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      'Ketuk peta untuk memindahkan pin lokasi',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                      ),
                    ),
                    if (point != null)
                      Text(
                        '${point.latitude.toStringAsFixed(5)}, ${point.longitude.toStringAsFixed(5)}',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: Colors.grey.shade600,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFloatingControls() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        FloatingActionButton.small(
          heroTag: 'my_location_fab',
          onPressed: _isLocating ? null : _moveToMyLocation,
          tooltip: 'Lokasi Saya',
          backgroundColor: Colors.white,
          foregroundColor: Theme.of(context).colorScheme.primary,
          elevation: 3,
          child: _isLocating
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.my_location_rounded),
        ),
        const SizedBox(height: 12),
        if (_isPicking)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              FloatingActionButton.extended(
                heroTag: 'cancel_pick_fab',
                onPressed: () {
                  setState(() {
                    _isPicking = false;
                    _pickedPoint = null;
                  });
                },
                backgroundColor: Colors.white,
                foregroundColor: Colors.grey.shade800,
                icon: const Icon(Icons.close_rounded),
                label: const Text('Batal'),
              ),
              const SizedBox(width: 10),
              FloatingActionButton.extended(
                heroTag: 'confirm_pick_fab',
                onPressed: _pickedPoint == null
                    ? null
                    : () {
                        final selectedPoint = _pickedPoint!;
                        setState(() {
                          _isPicking = false;
                          _pickedPoint = null;
                        });
                        _showAddLocationSheet(selectedPoint);
                      },
                icon: const Icon(Icons.check_rounded),
                label: const Text('Konfirmasi Titik'),
              ),
            ],
          )
        else
          FloatingActionButton.extended(
            heroTag: 'add_recommendation_fab',
            onPressed: _isLocating ? null : _addRecommendation,
            icon: const Icon(Icons.add_location_alt_rounded),
            label: const Text('Rekomendasiin!'),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.local_dining_rounded, size: 22),
            SizedBox(width: 8),
            Text('KulinerHunt'),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Muat ulang lokasi',
            onPressed: _isLoading ? null : _fetchLocations,
            icon: _isLoading
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.2,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: Stack(
        children: [
          FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCenter: _initialCenter,
              initialZoom: 14,
              onTap: (tapPosition, point) {
                if (_isPicking) {
                  setState(() => _pickedPoint = point);
                }
              },
            ),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.example.kuliner_hunt',
              ),
              MarkerLayer(markers: _locations.map(_buildMarker).toList()),
              if (_isPicking && _pickedPoint != null)
                MarkerLayer(
                  markers: [
                    Marker(
                      point: _pickedPoint!,
                      width: 56,
                      height: 56,
                      alignment: Alignment.topCenter,
                      child: const Icon(
                        Icons.location_pin,
                        color: Colors.deepOrange,
                        size: 52,
                        shadows: [
                          Shadow(
                            color: Colors.black38,
                            blurRadius: 8,
                            offset: Offset(0, 4),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              const RichAttributionWidget(
                attributions: [
                  TextSourceAttribution('OpenStreetMap contributors'),
                ],
              ),
            ],
          ),
          if (_isLoading)
            const Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: LinearProgressIndicator(minHeight: 3),
            ),
          if (_isPicking) _buildPickingBanner(),
        ],
      ),
      floatingActionButton: _buildFloatingControls(),
    );
  }
}
