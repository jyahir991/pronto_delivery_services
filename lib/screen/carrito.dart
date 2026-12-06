import 'dart:collection';
import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:pronto_delivery_services/screen/menu.dart';
import 'package:provider/provider.dart';
import 'package:pronto_delivery_services/theme/app_colors.dart';
import 'package:pronto_delivery_services/models/cart_provider.dart'
    as cart_model;
import 'package:pronto_delivery_services/widgets/delivery_background.dart';

// Clave de agrupación por comercio: usa storeId si existe; si no, storeName.
class StoreKey {
  final String? id;
  final String? name;
  const StoreKey({this.id, this.name});

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! StoreKey) return false;
    if (id != null && other.id != null) return id == other.id;
    final a = (name ?? '').trim().toLowerCase();
    final b = (other.name ?? '').trim().toLowerCase();
    return a == b;
  }

  @override
  int get hashCode {
    if (id != null) return id.hashCode;
    return (name ?? '').trim().toLowerCase().hashCode;
  }

  String get label {
    if ((name?.trim().isNotEmpty ?? false)) return name!.trim();
    if ((id?.trim().isNotEmpty ?? false)) return 'Comercio $id';
    return 'Sin comercio';
  }
}

class CartItem {
  final String id;
  final String name;
  final double price;
  final int quantity;
  final String imageUrl;
  final String? storeId;
  final String? storeName;
  final String? instructions;
  final int? cantidadDisponible;
  final int? stockOriginal; // ← NUEVO: stock inicial sin modificar

  CartItem({
    required this.id,
    required this.name,
    required this.price,
    required this.quantity,
    required this.imageUrl,
    this.storeId,
    this.storeName,
    this.instructions,
    this.cantidadDisponible,
    this.stockOriginal, // ← NUEVO
  });

  double get subtotal => price * quantity;

  CartItem copyWith({
    String? id,
    String? name,
    double? price,
    int? quantity,
    String? imageUrl,
    String? storeId,
    String? storeName,
    String? instructions,
    bool? hasStock,
    int? cantidadDisponible,
    int? stockOriginal,
  }) {
    return CartItem(
      id: id ?? this.id,
      name: name ?? this.name,
      price: price ?? this.price,
      quantity: quantity ?? this.quantity,
      imageUrl: imageUrl ?? this.imageUrl,
      storeId: storeId ?? this.storeId,
      storeName: storeName ?? this.storeName,
      instructions: instructions ?? this.instructions,
      cantidadDisponible: cantidadDisponible ?? this.cantidadDisponible,
      stockOriginal: stockOriginal ?? this.stockOriginal, // ← NUEVO
    );
  }
}

class CarritoScreen extends StatefulWidget {
  final List<CartItem> items;
  final Function(String id, int newQuantity) onQuantityChanged;

  const CarritoScreen({
    Key? key,
    required this.items,
    required this.onQuantityChanged,
  }) : super(key: key);

  @override
  State<CarritoScreen> createState() => _CarritoScreenState();
}

class _CarritoScreenState extends State<CarritoScreen> {
  late List<CartItem> _items;
  late PageController _pageController;
  int _currentPage = 0;
  String? _animatingItemId; // ← CAMBIO: ID del item que está siendo animado

  final List<String> _adImages = [
    'https://images.unsplash.com/photo-1607082348824-0a96f2a4b9da?w=800',
    'https://images.unsplash.com/photo-1513104890138-7c749659a591?w=800',
    'https://images.unsplash.com/photo-1546069901-ba9599a7e63c?w=800',
    'https://images.unsplash.com/photo-1565299624946-b28f40a0ae38?w=800',
    'https://images.unsplash.com/photo-1540189549336-e6e99c3679fe?w=800',
  ];

  @override
  void initState() {
    super.initState();
    _items = List.from(widget.items);
    _pageController = PageController(initialPage: 0);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _startAutoScroll();

      // COMENTADO: Esto alteraba el stock original convirtiéndolo en el restante
      /*
      final cp = Provider.of<cart_model.CartProvider>(context, listen: false);
      setState(() {
        _items = _items.map((it) {
          return it.copyWith(
            stockOriginal: it.cantidadDisponible,
            cantidadDisponible: it.cantidadDisponible,
          );
        }).toList();
      });
      for (final it in _items) {
        if (!cp.items.containsKey(it.id)) {
          cp.addItem(...);
        }
      }
      */
    });
  }

  void _startAutoScroll() {
    Future.delayed(const Duration(seconds: 3), () {
      if (!mounted || !_pageController.hasClients) return;
      final nextPage = (_currentPage + 1) % _adImages.length;
      _pageController.animateToPage(
        nextPage,
        duration: const Duration(milliseconds: 400),
        curve: Curves.easeInOut,
      );
      _startAutoScroll();
    });
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  String _formatNumber(num value, {int decimalDigits = 0}) {
    final parts = value.toStringAsFixed(decimalDigits).split('.');
    final integerPart = parts.first.replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (_) => ',',
    );
    return parts.length == 1 ? integerPart : '$integerPart.${parts[1]}';
  }

  // Controla actualización respetando stock
  void _updateQuantityById(String itemId, int delta) {
    final index = _items.indexWhere((it) => it.id == itemId);
    if (index == -1) return;
    final current = _items[index];
    final newQuantity = current.quantity + delta;

    // Obtener stock original del provider
    final cartProvider = Provider.of<cart_model.CartProvider>(
      context,
      listen: false,
    );
    final stockOriginal = cartProvider.getProductAvailableQuantity(itemId);

    debugPrint('=== ACTUALIZAR CANTIDAD ===');
    debugPrint('Producto: ${current.name}');
    debugPrint('Stock original: $stockOriginal');
    debugPrint('Cantidad actual: ${current.quantity}');
    debugPrint('Nueva cantidad: $newQuantity');

    // Validación contra stock original
    if (delta > 0 && stockOriginal != null && newQuantity > stockOriginal) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Stock insuficiente. Disponible: ${_formatNumber(stockOriginal)}',
          ),
          backgroundColor: Colors.red,
          duration: const Duration(seconds: 2),
        ),
      );
      return;
    }

    if (newQuantity <= 0) {
      _removeItemById(itemId, showSnack: false);
      return;
    }

    final updated = current.copyWith(quantity: newQuantity);

    setState(() {
      _items[index] = updated;
      _animatingItemId = itemId; // ← Marcar este item como animado
    });

    // Animación del total
    Future.delayed(const Duration(milliseconds: 300), () {
      if (mounted) {
        setState(() {
          _animatingItemId = null; // ← Limpiar después de la animación
        });
      }
    });

    widget.onQuantityChanged(itemId, newQuantity);
    cartProvider.updateQuantity(itemId, newQuantity);

    debugPrint('✓ Cantidad actualizada');
  }

  void _removeItemById(
    String itemId, {
    bool showSnack = true,
    bool notifyProvider = true,
  }) {
    final index = _items.indexWhere((it) => it.id == itemId);
    if (index == -1) return;
    final removed = _items[index];

    setState(() {
      _items.removeAt(index);
    });

    if (notifyProvider) {
      final cartProvider = Provider.of<cart_model.CartProvider>(
        context,
        listen: false,
      );
      if (cartProvider.items.containsKey(itemId)) {
        cartProvider.removeItem(itemId);
      }
      widget.onQuantityChanged(itemId, 0);
    }

    if (showSnack) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${removed.name} eliminado del carrito'),
          duration: const Duration(seconds: 2),
          backgroundColor: Colors.redAccent,
        ),
      );
    }
  }

  LinkedHashMap<StoreKey, List<CartItem>> _groupByStore(List<CartItem> items) {
    final map = LinkedHashMap<StoreKey, List<CartItem>>();
    for (final item in items) {
      final key = StoreKey(id: item.storeId, name: item.storeName);
      map.putIfAbsent(key, () => []);
      map[key]!.add(item);
    }
    return map;
  }

  Widget _buildAdCarousel() {
    return SizedBox(
      height: 180,
      child: Stack(
        children: [
          PageView.builder(
            controller: _pageController,
            onPageChanged: (index) {
              setState(() {
                _currentPage = index;
              });
            },
            itemCount: _adImages.length,
            itemBuilder: (context, index) {
              return Container(
                margin: const EdgeInsets.symmetric(horizontal: 0),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(0),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.2),
                      blurRadius: 8,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(0),
                  child: Image.network(
                    _adImages[index],
                    fit: BoxFit.cover,
                    loadingBuilder: (context, child, loadingProgress) {
                      if (loadingProgress == null) return child;
                      return Container(
                        color: Colors.grey[300],
                        child: const Center(child: CircularProgressIndicator()),
                      );
                    },
                    errorBuilder: (_, __, ___) => Container(
                      color: Colors.grey[300],
                      child: const Icon(Icons.image, size: 64),
                    ),
                  ),
                ),
              );
            },
          ),
          Positioned(
            bottom: 8,
            left: 0,
            right: 0,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(
                _adImages.length,
                (index) => Container(
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  width: _currentPage == index ? 10 : 6,
                  height: 6,
                  decoration: BoxDecoration(
                    color: _currentPage == index
                        ? AppColors.accent
                        : Colors.white.withOpacity(0.5),
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStoreHeader(StoreKey storeKey, List<CartItem> items) {
    final storeTotal = items.fold<double>(0.0, (sum, it) => sum + it.subtotal);
    // Verificar si algún item de este store está siendo animado
    final isAnimating = items.any((it) => it.id == _animatingItemId);

    return Container(
      margin: const EdgeInsets.only(top: 8, bottom: 6),
      padding: const EdgeInsets.only(left: 12, right: 18, top: 10, bottom: 10),
      decoration: BoxDecoration(
        color: AppColors.accent.withOpacity(1),
        borderRadius: BorderRadius.circular(10),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.8),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          const Icon(FontAwesomeIcons.store, color: AppColors.darkGrey),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              storeKey.label,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: AppColors
                    .darkGrey, // Nombre del comercio destacado en color oscuro para contraste
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          AnimatedScale(
            scale: isAnimating ? 1.1 : 1.0,
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeInOut,
            child: Text(
              '\$${_formatNumber(storeTotal, decimalDigits: 2)}',
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w900,
                color: AppColors
                    .darkGrey, // Subtotal del comercio destacado en color claro para resaltar aún más
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCartItem(CartItem item) {
    final hasInstructions = (item.instructions?.trim().isNotEmpty ?? false);
    final isAnimating =
        item.id ==
        _animatingItemId; // ← Verificar si este item está siendo animado

    // Acceder al inventario actual desde el provider
    final cartProvider = Provider.of<cart_model.CartProvider>(context);
    final stockOriginal =
        cartProvider.getProductAvailableQuantity(item.id) ??
        item.cantidadDisponible;
    final stockDisponible = stockOriginal != null
        ? (stockOriginal - item.quantity).clamp(0, stockOriginal)
        : null;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Dismissible(
        key: ValueKey(item.id),
        background: Container(
          decoration: BoxDecoration(
            color: Colors.red,
            borderRadius: BorderRadius.circular(12),
          ),
          alignment: Alignment.centerRight,
          padding: const EdgeInsets.only(right: 20),
          child: const Icon(Icons.delete, color: Colors.white, size: 28),
        ),
        direction: DismissDirection.endToStart,
        onDismissed: (_) {
          _removeItemById(item.id);
        },
        child: Padding(
          padding: const EdgeInsets.only(
            left: 5,
            right: 5,
            top: 12,
            bottom: 12,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              SizedBox(
                width: 80,
                height: 80,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Positioned.fill(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: item.imageUrl.isNotEmpty
                            ? Image.network(
                                item.imageUrl,
                                fit: BoxFit.cover,
                                errorBuilder: (_, __, ___) => Container(
                                  color: Colors.grey[200],
                                  child: const Icon(
                                    Icons.image,
                                    size: 40,
                                    color: Colors.grey,
                                  ),
                                ),
                              )
                            : Container(
                                color: Colors.grey[200],
                                child: const Icon(
                                  Icons.image,
                                  size: 40,
                                  color: Colors.grey,
                                ),
                              ),
                      ),
                    ),
                    if (hasInstructions)
                      Positioned(
                        top: -8,
                        right: -8,
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            padding: EdgeInsets.zero,
                            minimumSize: const Size(40, 40),
                            shape: const CircleBorder(),
                            backgroundColor: Colors.redAccent,
                            elevation: 0,
                          ),
                          onPressed: () {
                            _showInstructionSheet(
                              item.instructions!.trim(),
                              item.id,
                            );
                          },
                          child: const Icon(
                            Icons.speaker_notes,
                            size: 20,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    if (!hasInstructions && stockOriginal == null)
                      Positioned(
                        top: -8,
                        right: -8,
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            padding: EdgeInsets.zero,
                            minimumSize: const Size(40, 40),
                            shape: const CircleBorder(),
                            backgroundColor: Colors.green,
                            elevation: 0,
                          ),
                          onPressed: () {
                            _addInstructionSheet(item.id);
                          },
                          child: const Icon(
                            Icons.add,
                            size: 20,
                            color: Colors.white,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(left: 7),
                      child: Text(
                        item.name,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: AppColors.darkGrey,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Padding(
                      padding: const EdgeInsets.only(left: 7),
                      child: Text(
                        '\$${_formatNumber(item.price, decimalDigits: 2)}',
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: Colors.redAccent,
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.only(left: 7, top: 2),
                      child: Text(
                        stockOriginal != null
                            ? 'Stock: ${_formatNumber(stockOriginal)} | Disponibles: ${_formatNumber(stockDisponible ?? 0)}'
                            : 'Sin control de stock',
                        style: TextStyle(
                          fontSize: 12,
                          color: stockDisponible != null && stockDisponible <= 5
                              ? Colors.red
                              : Colors.grey[500],
                          fontWeight:
                              stockDisponible != null && stockDisponible <= 5
                              ? FontWeight.bold
                              : FontWeight.normal,
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                    ),
                    const SizedBox(height: 5),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.remove_circle_outline),
                          onPressed: () => _updateQuantityById(item.id, -1),
                          iconSize: 20,
                          color: AppColors.darkGrey,
                          padding: const EdgeInsets.all(4),
                          constraints: const BoxConstraints(),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          child: AnimatedScale(
                            scale: isAnimating ? 1.2 : 1.0,
                            duration: const Duration(milliseconds: 300),
                            curve: Curves.easeInOut,
                            child: Text(
                              _formatNumber(item.quantity),
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: AppColors.darkGrey,
                              ),
                            ),
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.add_circle_outline),
                          onPressed: () => _updateQuantityById(item.id, 1),
                          iconSize: 20,
                          color: AppColors.darkGrey,
                          padding: const EdgeInsets.all(4),
                          constraints: const BoxConstraints(),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(right: 7),
                child: AnimatedScale(
                  scale: isAnimating ? 1.1 : 1.0,
                  duration: const Duration(milliseconds: 300),
                  curve: Curves.easeInOut,
                  child: Text(
                    '\$${_formatNumber(item.subtotal, decimalDigits: 2)}',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: AppColors.darkGrey,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final total = _items.fold<double>(0.0, (sum, item) => sum + item.subtotal);
    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: DeliveryBackground(
          child: Column(
            children: [
              Stack(
                children: [
                  _buildAdCarousel(),
                  SafeArea(
                    child: Row(
                      children: [
                        Padding(
                          padding: const EdgeInsets.all(16),
                          child: InkWell(
                            onTap: () {
                              // Simplemente regresar sin hacer cambios
                              Navigator.of(context).pop();
                            },
                            child: Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: AppColors.accent,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Icon(
                                Icons.arrow_back,
                                color: AppColors.darkGrey,
                                size: 26,
                              ),
                            ),
                          ),
                        ),
                        const Spacer(),
                        Padding(
                          padding: const EdgeInsets.all(16),
                          child: InkWell(
                            onTap: () {
                              // Regresar a la pantalla principal
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) => const MenuScreen(),
                                ),
                              );
                              ;
                            },
                            child: Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: AppColors.accent,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: FaIcon(
                                FontAwesomeIcons.home,
                                color: AppColors.darkGrey,
                                size: 26,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              Expanded(
                child: _items.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.shopping_cart_outlined,
                              size: 80,
                              color: Colors.grey[400],
                            ),
                            const SizedBox(height: 16),
                            Text(
                              'El carrito está vacío',
                              style: TextStyle(
                                fontSize: 18,
                                color: Colors.grey[600],
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      )
                    : ListView(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        children: [
                          for (final entry in _groupByStore(
                            _items,
                          ).entries) ...[
                            _buildStoreHeader(entry.key, entry.value),
                            const SizedBox(height: 6),
                            for (final item in entry.value)
                              _buildCartItem(item),
                            const SizedBox(height: 8),
                          ],
                        ],
                      ),
              ),
              if (_items.isNotEmpty)
                Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.1),
                        blurRadius: 8,
                        offset: const Offset(0, -2),
                      ),
                    ],
                  ),
                  padding: const EdgeInsets.all(16),
                  child: SafeArea(
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Padding(
                                padding: const EdgeInsets.only(left: 15),
                                child: Text(
                                  'Total a pagar',
                                  style: TextStyle(
                                    color: Colors.grey[600],
                                    fontSize: 14,
                                  ),
                                ),
                              ),
                              Padding(
                                padding: const EdgeInsets.only(left: 15),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    AnimatedScale(
                                      scale: _animatingItemId != null
                                          ? 1.15
                                          : 1.0,
                                      duration: const Duration(
                                        milliseconds: 300,
                                      ),
                                      curve: Curves.easeInOut,
                                      child: Text(
                                        '\$ ${_formatNumber(total, decimalDigits: 2)}',
                                        style: const TextStyle(
                                          color: AppColors.darkGrey,
                                          fontSize: 24,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 5),
                                    Column(
                                      children: [
                                        Text(
                                          'MXN',
                                          style: TextStyle(
                                            color: Colors.grey[600],
                                            fontSize: 12,
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              shadowColor: Colors.black,
                              backgroundColor: AppColors.accent,
                              padding: const EdgeInsets.symmetric(vertical: 16),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                              elevation: 2,
                            ),
                            onPressed: () {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('Checkout no implementado'),
                                  backgroundColor: AppColors.darkGrey,
                                ),
                              );
                            },
                            child: const Text(
                              'Pagar',
                              style: TextStyle(
                                color: AppColors.darkGrey,
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  void _showInstructionSheet(String text, String itemId) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) {
        return Padding(
          padding: EdgeInsets.only(
            left: 16,
            right: 16,
            top: 16,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 16,
          ),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.sticky_note_2_rounded,
                      color: Colors.black87,
                    ),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'Instrucciones de preparación',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                    ),
                    InkWell(
                      onTap: () {
                        Navigator.of(ctx).pop();
                        _editInstructionSheet(itemId, text);
                      },
                      child: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: AppColors.accent,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(
                          Icons.edit_square,
                          color: AppColors.darkGrey,
                          size: 24,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Padding(
                  padding: const EdgeInsets.only(left: 10),
                  child: Text(
                    text,
                    style: const TextStyle(fontSize: 14, color: Colors.black87),
                  ),
                ),
                const SizedBox(height: 20),
              ],
            ),
          ),
        );
      },
    );
  }

  void _editInstructionSheet(String itemId, String currentText) {
    final controller = TextEditingController(text: currentText);
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) {
        return Padding(
          padding: EdgeInsets.only(
            left: 16,
            right: 16,
            top: 16,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 16,
          ),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Editar instrucciones',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                ),
                const SizedBox(height: 5),
                const Text(
                  'Modifica los detalles de preparación',
                  style: TextStyle(color: Colors.black54),
                ),
                const SizedBox(height: 25),
                TextField(
                  cursorColor: AppColors.darkGrey,
                  controller: controller,
                  maxLines: 6,
                  textInputAction: TextInputAction.done,
                  decoration: const InputDecoration(
                    labelText: 'Instrucciones',
                    labelStyle: TextStyle(color: AppColors.darkGrey),
                    border: OutlineInputBorder(
                      borderSide: BorderSide(color: Colors.grey),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderSide: BorderSide(color: Colors.grey, width: 1.0),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderSide: BorderSide(
                        color: AppColors.darkGrey,
                        width: 2.0,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    TextButton(
                      onPressed: () => Navigator.of(ctx).pop(),
                      child: const Text(
                        'Cancelar',
                        style: TextStyle(color: AppColors.darkGrey),
                      ),
                    ),
                    const Spacer(),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.accent,
                      ),
                      onPressed: () {
                        final newText = controller.text.trim();
                        Navigator.of(ctx).pop();
                        _updateInstruction(itemId, newText);
                      },
                      child: const Text(
                        'Guardar',
                        style: TextStyle(color: AppColors.darkGrey),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _addInstructionSheet(String itemId) {
    final controller = TextEditingController();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) {
        return Padding(
          padding: EdgeInsets.only(
            left: 16,
            right: 16,
            top: 16,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 16,
          ),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Agregar instrucciones',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                ),
                const SizedBox(height: 5),
                const Text(
                  'Escribe detalles de preparación para este producto',
                  style: TextStyle(color: Colors.black54),
                ),
                const SizedBox(height: 25),
                TextField(
                  cursorColor: AppColors.darkGrey,
                  controller: controller,
                  maxLines: 6,
                  textInputAction: TextInputAction.done,
                  decoration: const InputDecoration(
                    labelText: 'Instrucciones',
                    labelStyle: TextStyle(color: AppColors.darkGrey),
                    border: OutlineInputBorder(
                      borderSide: BorderSide(color: Colors.grey),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderSide: BorderSide(color: Colors.grey, width: 1.0),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderSide: BorderSide(
                        color: AppColors.darkGrey,
                        width: 2.0,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    TextButton(
                      onPressed: () => Navigator.of(ctx).pop(),
                      child: const Text(
                        'Cancelar',
                        style: TextStyle(color: AppColors.darkGrey),
                      ),
                    ),
                    const Spacer(),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.accent,
                      ),
                      onPressed: () {
                        final newText = controller.text.trim();
                        Navigator.of(ctx).pop();
                        if (newText.isNotEmpty) {
                          _updateInstruction(itemId, newText);
                        }
                      },
                      child: const Text(
                        'Guardar',
                        style: TextStyle(
                          color: AppColors.darkGrey,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _updateInstruction(String itemId, String newInstruction) {
    final index = _items.indexWhere((it) => it.id == itemId);
    if (index == -1) return;
    setState(() {
      _items[index] = _items[index].copyWith(instructions: newInstruction);
    });
    final cartProvider = Provider.of<cart_model.CartProvider>(
      context,
      listen: false,
    );
    cartProvider.updateInstructions(itemId, newInstruction);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Instrucciones actualizadas'),
        duration: Duration(seconds: 2),
        backgroundColor: AppColors.darkGrey,
      ),
    );
  }
}
