// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import '../../core/database/unified_repository.dart';

class OperationsScreen extends StatefulWidget {
  final String initialSection;
  const OperationsScreen({super.key, this.initialSection = 'rackline'});

  @override
  State<OperationsScreen> createState() => _OperationsScreenState();
}

class _OperationsScreenState extends State<OperationsScreen> {
  final _repo = UnifiedRepository.instance;
  late String _section;
  List<Map<String, dynamic>> _assets = [];
  List<Map<String, dynamic>> _rackCabinets = [];
  List<Map<String, dynamic>> _rackDevices = [];
  List<Map<String, dynamic>> _rackConnections = [];
  List<Map<String, dynamic>> _workItems = [];
  String _selectedRack = 'RACK-A1';
  String _ticketFilter = 'all';

  int get _selectedRackUnits {
    final found = _rackCabinets.where((r) => r['name'] == _selectedRack).toList();
    if (found.isNotEmpty) return (found.first['units'] as int?) ?? 42;
    return 42;
  }

  @override
  void initState() {
    super.initState();
    _section = widget.initialSection;
    _load();
  }

  Future<void> _load() async {
    final assets = await _repo.listAll('it_assets', orderBy: 'id DESC');
    final cabinets = await _repo.listAll('rack_cabinets', orderBy: 'units DESC, name ASC');
    final rackDevs = await _repo.listAll('rack_devices', orderBy: 'u_start DESC');
    final rackConns = await _repo.listAll('rack_connections', orderBy: 'id DESC');
    final work = await _repo.listAll('work_items', orderBy: 'id DESC');
    if (mounted) {
      setState(() {
        _assets = assets;
        _rackCabinets = cabinets;
        if (cabinets.isNotEmpty && !cabinets.any((c) => c['name'] == _selectedRack)) {
          _selectedRack = cabinets.first['name'] as String;
        }
        _rackDevices = rackDevs;
        _rackConnections = rackConns;
        _workItems = work;
      });
    }
  }

  Future<void> _addRackCabinetDialog() async {
    final nameCtrl = TextEditingController();
    final locCtrl = TextEditingController(text: 'Server Room');
    int units = 24;
    String rackType = '4-Post Cabinet';

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlgState) => AlertDialog(
          title: const Text('Create New Rack'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Rack Name (e.g. EDGE-12U)')),
                DropdownButtonFormField<int>(
                  initialValue: units,
                  items: const [6, 9, 12, 16, 18, 24, 32, 36, 42, 45, 48]
                      .map((u) => DropdownMenuItem(value: u, child: Text('${u}U')))
                      .toList(),
                  onChanged: (v) => setDlgState(() => units = v ?? units),
                  decoration: const InputDecoration(labelText: 'Rack Height (U)'),
                ),
                DropdownButtonFormField<String>(
                  initialValue: rackType,
                  items: const ['4-Post Cabinet', '2-Post Open Frame', 'Wall Cabinet', 'Home Lab', 'PoE NVR Cabinet']
                      .map((t) => DropdownMenuItem(value: t, child: Text(t)))
                      .toList(),
                  onChanged: (v) => setDlgState(() => rackType = v ?? rackType),
                  decoration: const InputDecoration(labelText: 'Enclosure Type'),
                ),
                TextField(controller: locCtrl, decoration: const InputDecoration(labelText: 'Location')),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Create Rack')),
          ],
        ),
      ),
    );

    if (ok == true && nameCtrl.text.trim().isNotEmpty) {
      final newName = nameCtrl.text.trim();
      await _repo.insertRow('rack_cabinets', {
        'name': newName,
        'units': units,
        'rack_type': rackType,
        'location': locCtrl.text.trim(),
        'created_at': DateTime.now().toIso8601String(),
      });
      _selectedRack = newName;
      await _load();
    }
  }

  Future<void> _addAssetDialog() async {
    final tagCtrl = TextEditingController();
    final nameCtrl = TextEditingController();
    final ipCtrl = TextEditingController();
    final locCtrl = TextEditingController();
    String type = 'server';

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Add IT Asset / VM'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: tagCtrl, decoration: const InputDecoration(labelText: 'Asset Tag (e.g. SRV-01)')),
              TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Name')),
              DropdownButtonFormField<String>(
                initialValue: type,
                items: const ['server', 'rack', 'network', 'endpoint', 'mobile', 'vm']
                    .map((t) => DropdownMenuItem(value: t, child: Text(t.toUpperCase())))
                    .toList(),
                onChanged: (v) => type = v ?? type,
                decoration: const InputDecoration(labelText: 'Type'),
              ),
              TextField(controller: ipCtrl, decoration: const InputDecoration(labelText: 'IP Address (optional)')),
              TextField(controller: locCtrl, decoration: const InputDecoration(labelText: 'Location / Rack U')),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save')),
        ],
      ),
    );

    if (ok == true && nameCtrl.text.trim().isNotEmpty) {
      await _repo.insertRow('it_assets', {
        'asset_tag': tagCtrl.text.trim().isEmpty ? 'AST-${DateTime.now().millisecondsSinceEpoch % 10000}' : tagCtrl.text.trim(),
        'name': nameCtrl.text.trim(),
        'asset_type': type,
        'ip_address': ipCtrl.text.trim(),
        'location': locCtrl.text.trim(),
        'status': 'active',
        'updated_at': DateTime.now().toIso8601String(),
      });
      await _load();
    }
  }

  Future<void> _mountRackDeviceDialog({int? initialU}) async {
    final rackUnits = _selectedRackUnits;
    final tagCtrl = TextEditingController();
    final nameCtrl = TextEditingController();
    final wattsCtrl = TextEditingController(text: '250');
    final portsCtrl = TextEditingController(text: '24');
    int uStart = (initialU ?? rackUnits).clamp(1, rackUnits);
    int uHeight = 1;
    String deviceType = 'switch';
    String? errorMsg;

    final existingDevs = _rackDevices.where((d) => d['rack_name'] == _selectedRack).toList();
    final occupiedSlots = <int>{};
    for (final d in existingDevs) {
      final s = (d['u_start'] as int?) ?? 1;
      final h = (d['u_height'] as int?) ?? 1;
      for (var u = s; u > s - h && u >= 1; u--) {
        occupiedSlots.add(u);
      }
    }

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlgState) => AlertDialog(
          title: Text('Mount in $_selectedRack'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(controller: tagCtrl, decoration: const InputDecoration(labelText: 'Asset Tag (e.g. SW-CORE-01)')),
                TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Device Name')),
                DropdownButtonFormField<String>(
                  initialValue: deviceType,
                  items: const ['server', 'switch', 'firewall', 'pdu', 'ups', 'patch_panel', 'storage']
                      .map((t) => DropdownMenuItem(value: t, child: Text(t.toUpperCase())))
                      .toList(),
                  onChanged: (v) => setDlgState(() => deviceType = v ?? deviceType),
                  decoration: const InputDecoration(labelText: 'Equipment Type'),
                ),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<int>(
                        initialValue: uStart,
                        items: List.generate(rackUnits, (i) => rackUnits - i)
                            .map((u) => DropdownMenuItem(
                                  value: u,
                                  child: Text(occupiedSlots.contains(u) ? 'U$u (used)' : 'U$u'),
                                ))
                            .toList(),
                        onChanged: (v) => setDlgState(() {
                          uStart = v ?? uStart;
                          errorMsg = null;
                        }),
                        decoration: const InputDecoration(labelText: 'Top U-Slot'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: DropdownButtonFormField<int>(
                        initialValue: uHeight,
                        items: [1, 2, 3, 4, 6, 8]
                            .map((h) => DropdownMenuItem(value: h, child: Text('${h}U')))
                            .toList(),
                        onChanged: (v) => setDlgState(() {
                          uHeight = v ?? uHeight;
                          errorMsg = null;
                        }),
                        decoration: const InputDecoration(labelText: 'Height'),
                      ),
                    ),
                  ],
                ),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: portsCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Ports'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: wattsCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Power (W)'),
                      ),
                    ),
                  ],
                ),
                if (errorMsg != null) ...[
                  const SizedBox(height: 8),
                  Text(errorMsg!, style: const TextStyle(color: Color(0xFFFF4D5A), fontSize: 12)),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            FilledButton(
              onPressed: () {
                if (nameCtrl.text.trim().isEmpty) {
                  setDlgState(() => errorMsg = 'Device name is required.');
                  return;
                }
                final bottomU = uStart - uHeight + 1;
                if (bottomU < 1) {
                  setDlgState(() => errorMsg = '${uHeight}U at U$uStart exceeds rack bottom (U1).');
                  return;
                }
                for (var u = uStart; u >= bottomU; u--) {
                  if (occupiedSlots.contains(u)) {
                    setDlgState(() => errorMsg = 'Slot U$u is already occupied in $_selectedRack.');
                    return;
                  }
                }
                Navigator.pop(ctx, true);
              },
              child: const Text('Mount'),
            ),
          ],
        ),
      ),
    );

    if (ok == true && nameCtrl.text.trim().isNotEmpty) {
      final colorMap = {
        'server': '#0EA5E9',
        'switch': '#00E5C3',
        'firewall': '#FF4D5A',
        'pdu': '#F59E0B',
        'ups': '#F97316',
        'patch_panel': '#8B5CF6',
        'storage': '#38BDF8',
      };
      await _repo.insertRow('rack_devices', {
        'rack_name': _selectedRack,
        'u_start': uStart,
        'u_height': uHeight,
        'asset_tag': tagCtrl.text.trim().isEmpty ? 'DEV-${DateTime.now().millisecondsSinceEpoch % 1000}' : tagCtrl.text.trim(),
        'device_name': nameCtrl.text.trim(),
        'device_type': deviceType,
        'power_watts': int.tryParse(wattsCtrl.text.trim()) ?? 250,
        'ports_count': int.tryParse(portsCtrl.text.trim()) ?? 4,
        'color_hex': colorMap[deviceType] ?? '#0EA5E9',
        'created_at': DateTime.now().toIso8601String(),
      });
      await _load();
    }
  }

  Future<void> _addConnectionDialog({String? prefillSource}) async {
    final rackDevs = _rackDevices.where((d) => d['rack_name'] == _selectedRack).toList();
    final devNames = rackDevs.map((d) => d['device_name'] as String).toSet().toList();
    String selectedSrc = prefillSource != null && devNames.contains(prefillSource)
        ? prefillSource
        : (devNames.isNotEmpty ? devNames.first : '');
    String selectedDst = devNames.length > 1
        ? devNames.firstWhere((n) => n != selectedSrc, orElse: () => devNames.last)
        : (devNames.isNotEmpty ? devNames.first : '');
    final srcCtrl = TextEditingController(text: selectedSrc);
    final srcPortCtrl = TextEditingController(text: 'eth0 / Gi1/0/1');
    final dstCtrl = TextEditingController(text: selectedDst);
    final dstPortCtrl = TextEditingController(text: 'SFP+1');
    final vlanCtrl = TextEditingController(text: 'VLAN 10');
    String cableType = 'Cat6A';

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlgState) => AlertDialog(
          title: Text('Add Cable Link ($_selectedRack)'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (devNames.isNotEmpty)
                  DropdownButtonFormField<String>(
                    initialValue: selectedSrc,
                    items: devNames.map((n) => DropdownMenuItem(value: n, child: Text(n))).toList(),
                    onChanged: (v) {
                      if (v != null) {
                        setDlgState(() {
                          selectedSrc = v;
                          srcCtrl.text = v;
                        });
                      }
                    },
                    decoration: const InputDecoration(labelText: 'Source Device'),
                  )
                else
                  TextField(controller: srcCtrl, decoration: const InputDecoration(labelText: 'Source Device')),
                TextField(controller: srcPortCtrl, decoration: const InputDecoration(labelText: 'Source Port')),
                const SizedBox(height: 6),
                if (devNames.isNotEmpty)
                  DropdownButtonFormField<String>(
                    initialValue: selectedDst,
                    items: devNames.map((n) => DropdownMenuItem(value: n, child: Text(n))).toList(),
                    onChanged: (v) {
                      if (v != null) {
                        setDlgState(() {
                          selectedDst = v;
                          dstCtrl.text = v;
                        });
                      }
                    },
                    decoration: const InputDecoration(labelText: 'Target Device'),
                  )
                else
                  TextField(controller: dstCtrl, decoration: const InputDecoration(labelText: 'Target Device')),
                TextField(controller: dstPortCtrl, decoration: const InputDecoration(labelText: 'Target Port')),
                DropdownButtonFormField<String>(
                  initialValue: cableType,
                  items: const ['Cat6A', 'Fiber OM4', 'Fiber OS2', 'DAC 10G', 'Power C13', 'Console']
                      .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                      .toList(),
                  onChanged: (v) => setDlgState(() => cableType = v ?? cableType),
                  decoration: const InputDecoration(labelText: 'Cable / Link Type'),
                ),
                TextField(controller: vlanCtrl, decoration: const InputDecoration(labelText: 'VLAN / Circuit ID')),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Connect')),
          ],
        ),
      ),
    );

    if (ok == true && srcCtrl.text.trim().isNotEmpty && dstCtrl.text.trim().isNotEmpty) {
      await _repo.insertRow('rack_connections', {
        'rack_name': _selectedRack,
        'src_device': srcCtrl.text.trim(),
        'src_port': srcPortCtrl.text.trim(),
        'dst_device': dstCtrl.text.trim(),
        'dst_port': dstPortCtrl.text.trim(),
        'cable_type': cableType,
        'vlan': vlanCtrl.text.trim(),
        'created_at': DateTime.now().toIso8601String(),
      });
      await _load();
    }
  }

  Future<void> _addWorkItemDialog() async {
    final titleCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    final assigneeCtrl = TextEditingController(text: 'SOC / IT Ops');
    String itemType = 'ticket';
    String priority = 'medium';

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Create Ticket / Task / Incident'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                initialValue: itemType,
                items: const ['ticket', 'task', 'incident']
                    .map((t) => DropdownMenuItem(value: t, child: Text(t.toUpperCase())))
                    .toList(),
                onChanged: (v) => itemType = v ?? itemType,
                decoration: const InputDecoration(labelText: 'Record Type'),
              ),
              DropdownButtonFormField<String>(
                initialValue: priority,
                items: const ['low', 'medium', 'high', 'critical']
                    .map((t) => DropdownMenuItem(value: t, child: Text(t.toUpperCase())))
                    .toList(),
                onChanged: (v) => priority = v ?? priority,
                decoration: const InputDecoration(labelText: 'Priority'),
              ),
              TextField(controller: titleCtrl, decoration: const InputDecoration(labelText: 'Title / Subject')),
              TextField(controller: assigneeCtrl, decoration: const InputDecoration(labelText: 'Assignee')),
              TextField(
                controller: descCtrl,
                maxLines: 3,
                decoration: const InputDecoration(labelText: 'Description / SLA Notes'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Create')),
        ],
      ),
    );

    if (ok == true && titleCtrl.text.trim().isNotEmpty) {
      await _repo.insertRow('work_items', {
        'item_type': itemType,
        'title': titleCtrl.text.trim(),
        'description': descCtrl.text.trim(),
        'priority': priority,
        'status': 'open',
        'assignee': assigneeCtrl.text.trim(),
        'created_at': DateTime.now().toIso8601String(),
      });
      await _load();
    }
  }

  Color _hexToColor(String hex) {
    final cleaned = hex.replaceAll('#', '');
    final val = int.tryParse('FF$cleaned', radix: 16) ?? 0xFF0EA5E9;
    return Color(val);
  }

  Widget _buildRacklineTab() {
    final rackUnits = _selectedRackUnits;
    final devs = _rackDevices.where((d) => d['rack_name'] == _selectedRack).toList();
    final conns = _rackConnections.where((c) => c['rack_name'] == _selectedRack).toList();
    final totalWatts = devs.fold<int>(0, (sum, d) => sum + ((d['power_watts'] as int?) ?? 0));
    final usedUnits = devs.fold<int>(0, (sum, d) => sum + ((d['u_height'] as int?) ?? 1));

    // Map each U-slot (1..rackUnits) to the mounted device occupying it
    final Map<int, Map<String, dynamic>> slotOwner = {};
    for (final d in devs) {
      final start = (d['u_start'] as int?) ?? 1;
      final h = (d['u_height'] as int?) ?? 1;
      for (var u = start; u > start - h && u >= 1; u--) {
        slotOwner[u] = d;
      }
    }

    final rackItems = _rackCabinets.isNotEmpty
        ? _rackCabinets
        : [
            {'name': 'RACK-A1', 'units': 42, 'rack_type': 'Datacenter 4-Post'},
          ];

    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.view_module, color: Color(0xFF00E5C3)),
                    const SizedBox(width: 8),
                    Expanded(
                      child: DropdownButton<String>(
                        value: rackItems.any((r) => r['name'] == _selectedRack) ? _selectedRack : rackItems.first['name'] as String,
                        isExpanded: true,
                        items: rackItems
                            .map((r) => DropdownMenuItem(
                                  value: r['name'] as String,
                                  child: Text('${r['name']} (${r['units']}U • ${r['rack_type']})', overflow: TextOverflow.ellipsis),
                                ))
                            .toList(),
                        onChanged: (v) {
                          if (v != null) setState(() => _selectedRack = v);
                        },
                      ),
                    ),
                    const SizedBox(width: 6),
                    IconButton(
                      icon: const Icon(Icons.add_circle_outline, color: Color(0xFF0EA5E9)),
                      tooltip: 'New Rack',
                      onPressed: _addRackCabinetDialog,
                    ),
                    FilledButton.icon(
                      onPressed: () => _mountRackDeviceDialog(),
                      icon: const Icon(Icons.add_box, size: 18),
                      label: const Text('Mount'),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  '${devs.length} devices • $usedUnits/${rackUnits}U used • ${totalWatts}W draw • ${conns.length} cable links',
                  style: const TextStyle(fontSize: 12, color: Color(0xFF94A3B8)),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        // Dynamic U-Height Visual Rack Elevation Diagram
        Card(
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${rackUnits}U RACK ELEVATION DIAGRAM', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 0.8)),
                const SizedBox(height: 8),
                ...List.generate(rackUnits, (idx) {
                  final u = rackUnits - idx;
                  final dev = slotOwner[u];
                  final isTopOfDevice = dev != null && dev['u_start'] == u;
                  final color = dev != null ? _hexToColor((dev['color_hex'] as String?) ?? '#0EA5E9') : const Color(0xFF1E2B3E);
                  return InkWell(
                    onTap: dev == null
                        ? () => _mountRackDeviceDialog(initialU: u)
                        : () => showModalBottomSheet<void>(
                              context: context,
                              builder: (ctx) => Padding(
                                padding: const EdgeInsets.all(16),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  crossAxisAlignment: CrossAxisAlignment.stretch,
                                  children: [
                                    Text('${dev['device_name']} (${dev['asset_tag']})',
                                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                                    const SizedBox(height: 6),
                                    Text(
                                      'Slot: U${dev['u_start']} (${dev['u_height']}U) • Type: ${(dev['device_type'] as String).toUpperCase()} • ${dev['ports_count']} ports • ${dev['power_watts']}W',
                                      style: const TextStyle(fontSize: 12.5, color: Color(0xFF94A3B8)),
                                    ),
                                    const SizedBox(height: 12),
                                    Row(
                                      children: [
                                        Expanded(
                                          child: FilledButton.icon(
                                            onPressed: () {
                                              Navigator.pop(ctx);
                                              _addConnectionDialog(prefillSource: dev['device_name'] as String);
                                            },
                                            icon: const Icon(Icons.add_link),
                                            label: const Text('Connect Cable'),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        OutlinedButton.icon(
                                          onPressed: () async {
                                            Navigator.pop(ctx);
                                            await _repo.deleteById('rack_devices', dev['id']);
                                            await _load();
                                          },
                                          icon: const Icon(Icons.delete_outline, color: Color(0xFFFF4D5A)),
                                          label: const Text('Unmount'),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                    child: Container(
                      height: 22,
                      margin: const EdgeInsets.only(bottom: 2),
                      decoration: BoxDecoration(
                        color: dev != null ? color.withValues(alpha: 0.22) : const Color(0xFF090E17),
                        border: Border.all(color: dev != null ? color : const Color(0xFF1E2B3E)),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 30,
                            child: Text('U$u', style: const TextStyle(fontSize: 10, fontFamily: 'monospace', color: Color(0xFF94A3B8))),
                          ),
                          Expanded(
                            child: Text(
                              dev == null
                                  ? '— empty slot (tap to mount) —'
                                  : (isTopOfDevice
                                      ? '${dev['device_name']} [${dev['asset_tag']}] • ${dev['u_height']}U • ${dev['ports_count']}P • ${dev['power_watts']}W'
                                      : '↳ ${dev['device_name']} (occupied)'),
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: isTopOfDevice ? FontWeight.w600 : FontWeight.normal,
                                color: dev != null ? Colors.white : const Color(0xFF475569),
                              ),
                            ),
                          ),
                          if (isTopOfDevice)
                            InkWell(
                              onTap: () async {
                                await _repo.deleteById('rack_devices', dev['id']);
                                await _load();
                              },
                              child: const Icon(Icons.close, size: 14, color: Color(0xFFFF4D5A)),
                            ),
                        ],
                      ),
                    ),
                  );
                }),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        // Port & Cable Connections
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.cable, color: Color(0xFF0EA5E9), size: 18),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text('PORT & CABLE CONNECTIONS', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                    ),
                    OutlinedButton.icon(
                      onPressed: _addConnectionDialog,
                      icon: const Icon(Icons.add_link, size: 16),
                      label: const Text('Add Link'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                if (conns.isEmpty)
                  const Text('No rack cable connections defined yet.', style: TextStyle(fontSize: 12, color: Color(0xFF94A3B8)))
                else
                  ...conns.map((c) => ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.settings_ethernet, color: Color(0xFF00E5C3), size: 18),
                        title: Text('${c['src_device']} (${c['src_port']})  ⇄  ${c['dst_device']} (${c['dst_port']})',
                            style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
                        subtitle: Text('${c['cable_type']} • ${c['vlan'] ?? 'Untagged'}', style: const TextStyle(fontSize: 11)),
                        trailing: IconButton(
                          icon: const Icon(Icons.delete_outline, size: 18),
                          onPressed: () async {
                            await _repo.deleteById('rack_connections', c['id']);
                            await _load();
                          },
                        ),
                      )),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildTicketsTab() {
    final filtered = _ticketFilter == 'all'
        ? _workItems
        : _workItems.where((w) => w['item_type'] == _ticketFilter).toList();

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: ['all', 'ticket', 'task', 'incident'].map((f) {
                final selected = _ticketFilter == f;
                return Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: FilterChip(
                    label: Text(f.toUpperCase()),
                    selected: selected,
                    onSelected: (_) => setState(() => _ticketFilter = f),
                  ),
                );
              }).toList(),
            ),
          ),
        ),
        Expanded(
          child: filtered.isEmpty
              ? const Center(child: Text('No tickets, tasks, or incidents yet.'))
              : ListView.builder(
                  itemCount: filtered.length,
                  itemBuilder: (_, i) {
                    final w = filtered[i];
                    final status = (w['status'] as String?) ?? 'open';
                    final priority = (w['priority'] as String?) ?? 'medium';
                    return Card(
                      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                      child: ListTile(
                        leading: Chip(
                          label: Text('#${w['id']} ${(w['item_type'] as String).toUpperCase()}', style: const TextStyle(fontSize: 10)),
                        ),
                        title: Text(w['title'] as String, style: const TextStyle(fontWeight: FontWeight.w600)),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Priority: ${priority.toUpperCase()} • Status: ${status.toUpperCase()} • ${w['assignee'] ?? 'Unassigned'}'),
                            if ((w['description'] as String?)?.isNotEmpty == true)
                              Text(w['description'] as String, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11.5)),
                          ],
                        ),
                        trailing: PopupMenuButton<String>(
                          onSelected: (val) async {
                            if (val == 'delete') {
                              await _repo.deleteById('work_items', w['id']);
                            } else {
                              await _repo.updateRow('work_items', {'status': val}, 'id = ?', [w['id']]);
                            }
                            await _load();
                          },
                          itemBuilder: (_) => const [
                            PopupMenuItem(value: 'open', child: Text('Mark Open')),
                            PopupMenuItem(value: 'in_progress', child: Text('Mark In Progress')),
                            PopupMenuItem(value: 'done', child: Text('Mark Resolved / Done')),
                            PopupMenuItem(value: 'closed', child: Text('Close Ticket')),
                            PopupMenuItem(value: 'delete', child: Text('Delete')),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final title = switch (_section) {
      'rackline' => 'Rackline & Cabling',
      'tickets' => 'Tickets & Tasks',
      _ => 'IT Assets & Inventory',
    };

    return Scaffold(
      appBar: AppBar(title: Text(title)),
      floatingActionButton: FloatingActionButton(
        onPressed: () {
          if (_section == 'assets') _addAssetDialog();
          if (_section == 'rackline') _mountRackDeviceDialog();
          if (_section == 'tickets') _addWorkItemDialog();
        },
        child: const Icon(Icons.add),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
            child: SizedBox(
              width: double.infinity,
              child: SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'rackline', icon: Icon(Icons.view_module, size: 16), label: Text('Rackline')),
                  ButtonSegment(value: 'tickets', icon: Icon(Icons.confirmation_number, size: 16), label: Text('Tickets')),
                  ButtonSegment(value: 'assets', icon: Icon(Icons.dns, size: 16), label: Text('Assets')),
                ],
                selected: {_section},
                onSelectionChanged: (s) => setState(() => _section = s.first),
              ),
            ),
          ),
          Expanded(
            child: switch (_section) {
              'rackline' => _buildRacklineTab(),
              'tickets' => _buildTicketsTab(),
              _ => _assets.isEmpty
                  ? const Center(child: Text('No IT assets recorded yet.'))
                  : ListView.builder(
                      padding: const EdgeInsets.all(12),
                      itemCount: _assets.length,
                      itemBuilder: (_, i) {
                        final a = _assets[i];
                        return Card(
                          child: ListTile(
                            leading: const Icon(Icons.storage),
                            title: Text('${a['name']} (${a['asset_tag']})'),
                            subtitle: Text('${a['asset_type']} • ${a['ip_address'] ?? 'no IP'} • ${a['location'] ?? ''}'),
                            trailing: IconButton(
                              icon: const Icon(Icons.delete_outline),
                              onPressed: () async {
                                await _repo.deleteById('it_assets', a['id']);
                                await _load();
                              },
                            ),
                          ),
                        );
                      },
                    ),
            },
          ),
        ],
      ),
    );
  }
}
