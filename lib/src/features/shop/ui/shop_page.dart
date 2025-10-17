import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../core/design_system.dart';

final _supa = Supabase.instance.client;

class ShopPage extends StatefulWidget {
  const ShopPage({super.key});
  @override
  State<ShopPage> createState() => _ShopPageState();
}

class _ShopPageState extends State<ShopPage> {
  bool loading = true;
  List<Map<String, dynamic>> items = [];
  int coins = 0;

  @override
  void initState() {
    super.initState();
    _bootstrap();
  }

  Future<void> _bootstrap() async {
    final uid = _supa.auth.currentUser?.id;
    try {
      // El operador '!' indica que confiamos en que uid no será nulo, pero es más seguro manejar la posibilidad.
      if (uid == null) {
        // Manejar el caso de usuario no autenticado (por ejemplo, redirigir)
        return;
      }

      final p = await _supa.from('profiles').select('coins').eq('id', uid).maybeSingle();
      coins = (p?['coins'] ?? 0) as int;
      final res = await _supa.from('store_items').select().eq('active', true).order('price');
      items = (res as List).cast<Map<String, dynamic>>();
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  // Lógica de transacción: solo se llama DESPUÉS de la confirmación
  Future<void> _processPurchase(Map<String, dynamic> item, int price) async {
    final id = item['id'] as int;
    final uid = _supa.auth.currentUser!.id;

    setState(() => coins -= price); // Actualización optimista de la UI
    try {
      // 1. Insertar la compra
      await _supa.from('purchases').insert({'user_id': uid, 'item_id': id});
      // 2. Actualizar las monedas del perfil
      await _supa.from('profiles').update({'coins': coins}).eq('id', uid);
      
      // Éxito
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Compraste: ${item['title']}')),
      );
    } catch (_) {
      // Fallo: Refetch para revertir el cambio optimista de monedas
      _bootstrap();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Error al procesar la compra. Intenta de nuevo.')),
      );
    }
  }

  // Lógica de compra: maneja la validación y la confirmación
  Future<void> _buy(Map<String, dynamic> item) async {
    final price = (item['price'] as num).toInt();
    final title = item['title'] as String? ?? 'este artículo';

    // 1. Comprobar saldo
    if (coins < price) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No tienes suficientes monedas')),
      );
      return;
    }

    // 2. Mostrar diálogo de confirmación
    final confirm = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Confirmar Compra'),
          content: Text('¿Estás seguro de que quieres comprar "$title" por $price 🪙?'),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(context).pop(false), // No confirmar
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true), // Confirmar
              child: const Text('Comprar'),
            ),
          ],
        );
      },
    );
    
    // 3. Si el usuario confirma, llamar a la función de procesamiento
    if (confirm == true) {
      await _processPurchase(item, price);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Tienda'),
        actions: [
          Chip(
            avatar: const Icon(Icons.monetization_on, size: 18),
            label: Text('$coins'),
          ),
          const SizedBox(width: Gap.md),
        ],
      ),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : ListView.separated(
              padding: const EdgeInsets.all(Gap.lg),
              itemCount: items.length,
              separatorBuilder: (_, __) => const SizedBox(height: Gap.sm),
              itemBuilder: (_, i) {
                final it = items[i];
                // El botón ahora llama a la lógica que incluye el diálogo:
                return Card(
                  child: ListTile(
                    leading: const CircleAvatar(child: Icon(Icons.shopping_bag)),
                    title: Text(it['title'] ?? ''),
                    subtitle: Text(it['description'] ?? ''),
                    trailing: FilledButton(
                      onPressed: () => _buy(it), 
                      child: Text('${it['price']} 🪙'),
                    ),
                  ),
                );
              },
            ),
    );
  }
}