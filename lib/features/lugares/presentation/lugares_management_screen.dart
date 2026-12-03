import 'package:flutter/material.dart';
import '../data/lugares_management_repository.dart';

class LugaresManagementScreen extends StatefulWidget {
  const LugaresManagementScreen({super.key});

  @override
  State<LugaresManagementScreen> createState() => _LugaresManagementScreenState();
}

class _LugaresManagementScreenState extends State<LugaresManagementScreen> {
  final _repo = LugaresManagementRepository();
  bool _loading = true;
  List<Map<String, dynamic>> _lugares = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final data = await _repo.getAll();
      setState(() => _lugares = data);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No se pudo cargar la lista de lugares.')),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _agregar() async {
    final ctrl = TextEditingController();
    final nombre = await showDialog<String>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Nuevo lugar'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          textCapitalization: TextCapitalization.characters,
          decoration: const InputDecoration(labelText: 'Nombre', border: OutlineInputBorder()),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.of(context).pop(ctrl.text.trim()), child: const Text('Agregar')),
        ],
      ),
    );
    if (nombre == null || nombre.isEmpty) return;

    try {
      await _repo.create(nombre);
      _load();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No se pudo agregar (¿ya existe?).')),
        );
      }
    }
  }

  Future<void> _toggle(Map<String, dynamic> lugar) async {
    try {
      await _repo.toggle(lugar['id'] as int);
      _load();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No se pudo actualizar.')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Lugares')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _agregar,
        icon: const Icon(Icons.add_rounded),
        label: const Text('Agregar lugar'),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView.builder(
                padding: const EdgeInsets.all(12),
                itemCount: _lugares.length,
                itemBuilder: (context, index) {
                  final l = _lugares[index];
                  final activo = l['activo'] == true;
                  return Card(
                    margin: const EdgeInsets.only(bottom: 6),
                    child: ListTile(
                      title: Text(l['nombre'] as String),
                      trailing: Switch(value: activo, onChanged: (_) => _toggle(l)),
                    ),
                  );
                },
              ),
            ),
    );
  }
}