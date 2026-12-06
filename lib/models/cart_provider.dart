import 'package:flutter/foundation.dart';

class CartItem {
  final String id;
  final String name;
  final double price;
  int quantity;
  final String imageUrl;
  final String? storeId;
  final String? storeName;
  final String? instructions;
  final int? cantidadDisponible; // Cantidad disponible en inventario

  CartItem({
    required this.id,
    required this.name,
    required this.price,
    required this.quantity,
    required this.imageUrl,
    required this.storeId,
    required this.storeName,
    this.instructions,
    this.cantidadDisponible,
  });

  double get totalPrice => price * quantity;

  CartItem copyWith({
    int? quantity,
    String? instructions,
    int? cantidadDisponible, // ESTE campo se considera stock ORIGINAL
    String? storeId,
    String? storeName,
  }) {
    return CartItem(
      id: id,
      name: name,
      price: price,
      imageUrl: imageUrl,
      quantity: quantity ?? this.quantity,
      storeId: storeId ?? this.storeId,
      storeName: storeName ?? this.storeName,
      instructions: instructions ?? this.instructions,
      cantidadDisponible: cantidadDisponible ?? this.cantidadDisponible,
    );
  }
}

class CartProvider with ChangeNotifier {
  Map<String, CartItem> _items = {};

  Map<String, CartItem> get items => {..._items};

  int get itemCount => _items.length;

  int get totalQuantity => _items.values.fold(0, (sum, item) => sum + item.quantity);

  double get totalAmount => _items.values.fold(0.0, (sum, item) => sum + item.totalPrice);

  void addItem(
    String productId,
    String name,
    double price,
    String imageUrl, {
    String? storeId,
    String? storeName,
    String? instructions,
    int? cantidadDisponible,
  }) {
    if (_items.containsKey(productId)) {
      _items[productId]!.quantity++;
    } else {
      _items[productId] = CartItem(
        id: productId,
        name: name,
        price: price,
        imageUrl: imageUrl,
        quantity: 1,
        storeId: storeId,
        storeName: storeName,
        instructions: instructions,
        cantidadDisponible: cantidadDisponible,
      );
    }
    notifyListeners();
  }

  void updateQuantity(String productId, int newQ) {
    final it = _items[productId];
    if (it == null) return;
    if (newQ <= 0) {
      _items.remove(productId);
    } else {
      // IMPORTANTE: Solo actualizar quantity, NO tocar cantidadDisponible
      _items[productId] = it.copyWith(quantity: newQ);
    }
    notifyListeners();
  }

  void updateInstructions(String productId, String instr) {
    final it = _items[productId];
    if (it == null) return;
    _items[productId] = it.copyWith(instructions: instr);
    notifyListeners();
  }

  // ELIMINAR O COMENTAR este método completamente:
  /*
  void updateCantidadDisponible(String productId, int? nuevaCantidad) {
    final it = _items[productId];
    if (it == null) return;
    if (nuevaCantidad == null) return;
    _items[productId] = it.copyWith(cantidadDisponible: nuevaCantidad);
    notifyListeners();
  }
  */

  // Utilidad para consultar el stock original guardado en el provider
  int? getStockOriginal(String productId) {
    return _items[productId]?.cantidadDisponible;
  }

  // Método para obtener cantidad disponible de un producto
  int? getProductAvailableQuantity(String productId) {
    return _items[productId]?.cantidadDisponible;
  }

  // Método para actualizar cantidad disponible
  void updateProductAvailableQuantity(String productId, int newQuantity) {
    if (_items.containsKey(productId)) {
      _items[productId] = CartItem(
        id: _items[productId]!.id,
        name: _items[productId]!.name,
        price: _items[productId]!.price,
        quantity: _items[productId]!.quantity,
        imageUrl: _items[productId]!.imageUrl,
        storeId: _items[productId]!.storeId,
        storeName: _items[productId]!.storeName,
        instructions: _items[productId]!.instructions,
        cantidadDisponible: newQuantity,
      );
      notifyListeners();
    }
  }

  // Método para descontar del inventario
  bool decreaseProductStock(String productId, int amount) {
    final item = _items[productId];
    if (item?.cantidadDisponible == null) return true; // Sin control de stock
    
    final newStock = (item!.cantidadDisponible! - amount);
    if (newStock < 0) return false; // No hay suficiente stock
    
    updateProductAvailableQuantity(productId, newStock);
    return true;
  }

  // Método para aumentar el inventario
  void increaseProductStock(String productId, int amount) {
    final item = _items[productId];
    if (item?.cantidadDisponible == null) return; // Sin control de stock
    
    final newStock = item!.cantidadDisponible! + amount;
    updateProductAvailableQuantity(productId, newStock);
  }

  void updateStoreInfo(String productId, String merchantId, String merchantName) {
    final it = _items[productId];
    if (it == null) return;
    _items[productId] = it.copyWith(
      storeId: merchantId,
      storeName: merchantName,
    );
    notifyListeners();
  }

  void removeItem(String itemId) {
    _items.remove(itemId);
    notifyListeners();
  }

  void clear() {
    _items.clear();
    notifyListeners();
  }
}