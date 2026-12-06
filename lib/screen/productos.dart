import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:pronto_delivery_services/theme/app_colors.dart';
import 'package:pronto_delivery_services/models/cart_provider.dart'
    as cart_model;
import 'package:pronto_delivery_services/screen/carrito.dart' as cart_screen;

class Product {
  final String id;
  final String name;
  final int? cantidad;
  final double precio;
  final String imageUrl;

  Product({
    required this.id,
    required this.name,
    this.cantidad,
    required this.precio,
    required this.imageUrl,
  });
}

class ProductosScreen extends StatefulWidget {
  final List<Product> products;
  final Map<String, int> selectedQuantities;
  final Function(List<Product> products, Map<String, int> quantities)
  onProductsUpdated;
  final String merchantId;
  final String merchantName;

  const ProductosScreen({
    Key? key,
    required this.products,
    required this.selectedQuantities,
    required this.onProductsUpdated,
    required this.merchantId,
    required this.merchantName,
  }) : super(key: key);

  @override
  State<ProductosScreen> createState() => _ProductosScreenState();
}

class _ProductosScreenState extends State<ProductosScreen> {
  late List<Product> _products;
  late Map<String, int> _selectedQuantities;
  String _searchQuery = '';
  String? _animatingProductId; // ← NUEVO: rastrear producto siendo animado

  @override
  void initState() {
    super.initState();
    _products = List.from(widget.products);
    _selectedQuantities = Map.from(widget.selectedQuantities);

    // Sincronizar inventario inicial con CartProvider
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _syncInventoryWithProvider();
    });
  }

  void _syncInventoryWithProvider() {
    final cartProvider = Provider.of<cart_model.CartProvider>(
      context,
      listen: false,
    );

    for (var product in _products) {
      if (product.cantidad != null) {
        final existingQuantity = cartProvider.getProductAvailableQuantity(
          product.id,
        );
        if (existingQuantity == null) {
          // Inicializar en el provider si no existe
          cartProvider.addItem(
            product.id,
            product.name,
            product.precio,
            product.imageUrl,
            storeId: widget.merchantId,
            storeName: widget.merchantName,
            cantidadDisponible: product.cantidad,
          );
          cartProvider.removeItem(
            product.id,
          ); // Remover del carrito pero mantener la info
        }
      }
    }
  }

  void _onSearchChanged(String value) {
    setState(() {
      _searchQuery = value;
    });
  }

  void _updateQuantity(String productId, int newQuantity) {
    setState(() {
      _selectedQuantities[productId] = newQuantity;
      _animatingProductId = productId; // ← Activar animación
    });
    
    // Limpiar animación después de 300ms
    Future.delayed(const Duration(milliseconds: 300), () {
      if (mounted) {
        setState(() {
          _animatingProductId = null;
        });
      }
    });
    
    widget.onProductsUpdated(_products, _selectedQuantities);
  }

  void _addToCart(Product product, int selected, {String? instructions}) {
    final cartProvider = Provider.of<cart_model.CartProvider>(
      context,
      listen: false,
    );

    // Verificar stock disponible
    if (product.cantidad != null) {
      final availableStock =
          cartProvider.getProductAvailableQuantity(product.id) ??
          product.cantidad!;
      final currentInCart = cartProvider.items[product.id]?.quantity ?? 0;

      if (currentInCart + selected > availableStock) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Stock insuficiente. Disponible: $availableStock'),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 2),
          ),
        );
        return;
      }
    }

    cartProvider.addItem(
      product.id,
      product.name,
      product.precio,
      product.imageUrl,
      storeId: widget.merchantId,
      storeName: widget.merchantName,
      instructions: instructions,
      cantidadDisponible: product.cantidad,
    );

    if (selected > 1) {
      cartProvider.updateQuantity(product.id, selected);
    }

    // Animar el icono del carrito
    setState(() {
      _animatingProductId = product.id;
    });
    
    Future.delayed(const Duration(milliseconds: 300), () {
      if (mounted) {
        setState(() {
          _animatingProductId = null;
        });
      }
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          '${product.name} Agregado al carrito',
          style: const TextStyle(color: AppColors.darkGrey),
        ),
        backgroundColor: AppColors.accent,
        duration: const Duration(seconds: 2),
      ),
    );

    setState(() {}); // Refrescar UI
  }

  Future<void> _onAddPressed(Product product, int selected) async {
    final allowInstructions = product.cantidad == null;

    if (!allowInstructions) {
      _addToCart(product, selected);
      return;
    }

    final choice = await _showAddOptionsSheet();
    if (!mounted) return;

    if (choice == 'comment') {
      final instr = await _showInstructionInputSheet();
      if (!mounted) return;
      if (instr == null) return;
      _addToCart(product, selected, instructions: instr.trim());
    } else if (choice == 'continue') {
      _addToCart(product, selected);
    }
  }

  Future<String?> _showAddOptionsSheet() {
    return showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 8),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: Text(
                  '¿Deseas agregar una instrucción para la preparación?',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                ),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.edit_note, color: AppColors.darkGrey),
                title: const Text('Agregar instrucciones'),
                onTap: () => Navigator.of(ctx).pop('comment'),
              ),
              ListTile(
                leading: const Icon(
                  Icons.check_box_outlined,
                  color: AppColors.darkGrey,
                ),
                title: const Text('Continuar sin instrucciones'),
                onTap: () => Navigator.of(ctx).pop('continue'),
              ),
              const SizedBox(height: 8),
            ],
          ),
        );
      },
    );
  }

  Future<String?> _showInstructionInputSheet() {
    final controller = TextEditingController();
    return showModalBottomSheet<String>(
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
                  'Instrucciones para la preparación',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Escribe los detalles de preparación para este producto',
                  style: TextStyle(color: Colors.black54),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: controller,
                  maxLines: 6,
                  textInputAction: TextInputAction.done,
                  decoration: const InputDecoration(
                    labelText: 'Instrucciones', labelStyle: TextStyle(
                      color: AppColors.darkGrey,
                    ),
                    border: OutlineInputBorder(),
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
                      onPressed: () => Navigator.of(ctx).pop(null),
                      child: const Text('Cancelar',
                          style: TextStyle(color: AppColors.darkGrey)),
                    ),
                    const Spacer(),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.accent,
                      ),
                      onPressed: () => Navigator.of(ctx).pop(controller.text),
                      child: const Text(
                        'Guardar',
                        style: TextStyle(color: AppColors.darkGrey, fontWeight: FontWeight.w600),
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

  void _showImageViewer(String imageUrl, String tag) {
    if (imageUrl.isEmpty) return;

    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (context) {
        return Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.all(16),
          child: Stack(
            children: [
              Center(
                child: Hero(
                  tag: 'product-$tag',
                  child: InteractiveViewer(
                    panEnabled: true,
                    minScale: 0.8,
                    maxScale: 4.0,
                    child: Image.network(
                      imageUrl,
                      fit: BoxFit.contain,
                      errorBuilder: (ctx, e, st) => Container(
                        color: Colors.grey[300],
                        alignment: Alignment.center,
                        child: const Icon(
                          Icons.broken_image,
                          size: 64,
                          color: Colors.grey,
                        ),
                      ),
                      loadingBuilder: (ctx, child, progress) {
                        if (progress == null) return child;
                        return const SizedBox(
                          width: 100,
                          height: 100,
                          child: Center(
                            child: CircularProgressIndicator(
                              color: AppColors.accent,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ),
              Positioned(
                top: 8,
                right: 8,
                child: IconButton(
                  icon: const Icon(Icons.close, color: Colors.white),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildProductListItem(Product product, double iconButtonSize) {
    final selected = _selectedQuantities[product.id] ?? 1;
    final isAnimating = product.id == _animatingProductId; // ← Verificar si está siendo animado

    // Obtener stock disponible del provider
    final cartProvider = Provider.of<cart_model.CartProvider>(context);
    final availableStock =
        cartProvider.getProductAvailableQuantity(product.id) ??
        product.cantidad;
    final currentInCart = cartProvider.items[product.id]?.quantity ?? 0;

    return SizedBox(
      width: double.infinity,
      child: Card(
        color: Colors.white,
        elevation: 2,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: SizedBox(
                  width: 110,
                  height: 110,
                  child: product.imageUrl.isNotEmpty
                      ? InkWell(
                          onTap: () =>
                              _showImageViewer(product.imageUrl, product.id),
                          child: Hero(
                            tag: 'product-${product.id}',
                            child: Image.network(
                              product.imageUrl,
                              fit: BoxFit.cover,
                              errorBuilder: (ctx, e, st) => Container(
                                color: Colors.grey[300],
                                alignment: Alignment.center,
                                child: const Icon(
                                  Icons.image_not_supported,
                                  color: Colors.grey,
                                ),
                              ),
                            ),
                          ),
                        )
                      : Container(
                          color: Colors.white,
                          alignment: Alignment.center,
                          child: const Icon(Icons.image, color: Colors.grey),
                        ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.start,
                  children: [
                    Text(
                      product.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '\$${product.precio.toStringAsFixed(2)}',
                      style: const TextStyle(
                        color: Colors.redAccent,
                        fontWeight: FontWeight.w800,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      availableStock != null
                          ? 'Disponible: $availableStock${currentInCart > 0 ? " (En carrito: $currentInCart)" : ""}'
                          : 'Sin control de stock',
                      style: TextStyle(
                        fontSize: 12,
                        color: availableStock != null && availableStock <= 5
                            ? Colors.red
                            : Colors.grey,
                        fontWeight:
                            availableStock != null && availableStock <= 5
                            ? FontWeight.bold
                            : FontWeight.normal,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Transform.translate(
                          offset: const Offset(-14, 0),
                          child: IconButton(
                            iconSize: iconButtonSize,
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(),
                            icon: const Icon(Icons.remove_circle_outline),
                            onPressed: selected > 1
                                ? () =>
                                      _updateQuantity(product.id, selected - 1)
                                : null,
                          ),
                        ),
                        Transform.translate(
                          offset: const Offset(-14, 0),
                          child: Container(
                            width: 20,
                            alignment: Alignment.center,
                            child: AnimatedScale(
                              scale: isAnimating ? 1.3 : 1.0,
                              duration: const Duration(milliseconds: 300),
                              curve: Curves.easeInOut,
                              child: Text(
                                '$selected',
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ),
                        ),
                        Transform.translate(
                          offset: const Offset(-14, 0),
                          child: IconButton(
                            iconSize: iconButtonSize,
                            constraints: const BoxConstraints(),
                            icon: const Icon(Icons.add_circle_outline),
                            onPressed: () =>
                                _updateQuantity(product.id, selected + 1),
                          ),
                        ),
                        const Spacer(),
                        ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.accent,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                          ),
                          onPressed: () => _onAddPressed(product, selected),
                          child: const Text(
                            'Agregar',
                            style: TextStyle(
                              fontSize: 14,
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
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildProductGridItem(Product product, double iconButtonSize) {
    final selected = _selectedQuantities[product.id] ?? 1;
    final isAnimating = product.id == _animatingProductId; // ← Verificar si está siendo animado
    
    // Obtener stock disponible del provider
    final cartProvider = Provider.of<cart_model.CartProvider>(context);
    final availableStock =
        cartProvider.getProductAvailableQuantity(product.id) ??
        product.cantidad;
    final currentInCart = cartProvider.items[product.id]?.quantity ?? 0;

    return Card(
      color: Colors.white,
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: ClipRRect(
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(12),
              ),
              child: product.imageUrl.isNotEmpty
                  ? InkWell(
                      onTap: () =>
                          _showImageViewer(product.imageUrl, product.id),
                      child: Hero(
                        tag: 'product-${product.id}',
                        child: Image.network(
                          product.imageUrl,
                          fit: BoxFit.cover,
                          width: double.infinity,
                          errorBuilder: (ctx, e, st) => Container(
                            color: Colors.white,
                            alignment: Alignment.center,
                            child: const Icon(
                              Icons.image_not_supported,
                              color: Colors.grey,
                            ),
                          ),
                        ),
                      ),
                    )
                  : Container(
                      color: Colors.white,
                      alignment: Alignment.center,
                      child: const Icon(Icons.image, color: Colors.grey),
                    ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  product.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '\$ ${product.precio.toStringAsFixed(2)}',
                  style: const TextStyle(
                    color: Colors.redAccent,
                    fontWeight: FontWeight.w800,
                    fontSize: 16,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  product.cantidad != null
                      ? 'Disponible: $availableStock${currentInCart > 0 ? "  (En carrito: $currentInCart)" : ""}'
                      : 'Sin control de stock',
                  style: const TextStyle(fontSize: 12, color: Colors.grey),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    IconButton(
                      iconSize: iconButtonSize,
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                      icon: const Icon(Icons.remove_circle_outline),
                      onPressed: selected > 1
                          ? () => _updateQuantity(product.id, selected - 1)
                          : null,
                    ),
                    Container(
                      width: 36,
                      alignment: Alignment.center,
                      child: AnimatedScale(
                        scale: isAnimating ? 1.3 : 1.0,
                        duration: const Duration(milliseconds: 300),
                        curve: Curves.easeInOut,
                        child: Text(
                          '$selected',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                    ),
                    IconButton(
                      iconSize: iconButtonSize,
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                      icon: const Icon(Icons.add_circle_outline),
                      onPressed: () =>
                          _updateQuantity(product.id, selected + 1),
                    ),
                    const Spacer(),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.accent,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                      ),
                      onPressed: () => _onAddPressed(product, selected),
                      child: const Text(
                        'Agregar',
                        style: TextStyle(
                          fontSize: 14,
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
        ],
      ),
    );
  }

  void openCart() {
    final cartProvider = Provider.of<cart_model.CartProvider>(
      context,
      listen: false,
    );

    final itemsForScreen = cartProvider.items.values.map((it) {
      return cart_screen.CartItem(
        id: it.id,
        name: it.name,
        price: it.price,
        quantity: it.quantity,
        imageUrl: it.imageUrl,
        storeId: it.storeId,
        storeName: it.storeName,
        instructions: it.instructions,
      );
    }).toList();

    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => cart_screen.CarritoScreen(
          items: itemsForScreen,
          onQuantityChanged: (id, newQty) {},
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final horizontalPadding = (width * 0.04).clamp(8.0, 24.0);
        final crossAxisCount = width >= 1000
            ? 4
            : width >= 700
            ? 3
            : 2;
        final childAspectRatio = width >= 1000
            ? 0.85
            : width >= 700
            ? 0.78
            : 0.72;
        final iconButtonSize = (width < 350) ? 20.0 : 24.0;

        final displayedProducts = _searchQuery.trim().isEmpty
            ? _products
            : _products
                  .where(
                    (p) => p.name.toLowerCase().contains(
                      _searchQuery.toLowerCase(),
                    ),
                  )
                  .toList();

        return Column(
          children: [
            Padding(
              padding: EdgeInsets.symmetric(
                horizontal: horizontalPadding,
                vertical: 15,
              ),
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                ),
                constraints: const BoxConstraints(minHeight: 44),
                child: TextField(
                  textAlignVertical: TextAlignVertical.center,
                  onChanged: _onSearchChanged,
                  cursorColor: AppColors.darkGrey,
                  style: const TextStyle(color: AppColors.darkGrey),
                  decoration: InputDecoration(
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(vertical: 10),
                    hintText: 'Buscar producto...',
                    hintStyle: const TextStyle(color: AppColors.darkGrey),
                    prefixIcon: const Icon(
                      Icons.search,
                      color: AppColors.darkGrey,
                    ),
                    suffixIcon: _searchQuery.isNotEmpty
                        ? IconButton(
                            icon: const Icon(
                              Icons.clear,
                              color: AppColors.darkGrey,
                            ),
                            onPressed: () => _onSearchChanged(''),
                          )
                        : null,
                    border: InputBorder.none,
                  ),
                ),
              ),
            ),
            Expanded(
              child: displayedProducts.isEmpty
                  ? const Center(
                      child: Text(
                        'No se encontraron productos',
                        style: TextStyle(color: Colors.white),
                      ),
                    )
                  : Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: horizontalPadding,
                      ),
                      child: width < 480
                          ? ListView.separated(
                              padding: const EdgeInsets.only(
                                bottom: 16,
                                top: 4,
                              ),
                              itemCount: displayedProducts.length,
                              separatorBuilder: (_, __) =>
                                  const SizedBox(height: 12),
                              itemBuilder: (context, index) {
                                return _buildProductListItem(
                                  displayedProducts[index],
                                  iconButtonSize,
                                );
                              },
                            )
                          : GridView.builder(
                              padding: const EdgeInsets.only(bottom: 4, top: 4),
                              gridDelegate:
                                  SliverGridDelegateWithFixedCrossAxisCount(
                                    crossAxisCount: crossAxisCount,
                                    childAspectRatio: childAspectRatio,
                                    crossAxisSpacing: 12,
                                    mainAxisSpacing: 12,
                                  ),
                              itemCount: displayedProducts.length,
                              itemBuilder: (context, index) {
                                return _buildProductGridItem(
                                  displayedProducts[index],
                                  iconButtonSize,
                                );
                              },
                            ),
                    ),
            ),
          ],
        );
      },
    );
  }
}
