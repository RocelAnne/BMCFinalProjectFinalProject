// lib/providers/cart_provider.dart

import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

/// -----------------------------
/// CartItem Model
/// -----------------------------
class CartItem {
  final String id;
  final String name;
  final double price;
  int quantity;

  CartItem({
    required this.id,
    required this.name,
    required this.price,
    this.quantity = 1,
  });

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'price': price,
      'quantity': quantity,
    };
  }

  factory CartItem.fromJson(Map<String, dynamic> json) {
    return CartItem(
      id: json['id'],
      name: json['name'],
      price: json['price'],
      quantity: json['quantity'],
    );
  }
}

/// -----------------------------
/// CartProvider
/// -----------------------------
class CartProvider with ChangeNotifier {
  List<CartItem> _items = [];
  String? _userId;
  StreamSubscription? _authSubscription;

  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  /// -----------------------------
  /// Getters
  /// -----------------------------
  List<CartItem> get items => _items;

  int get itemCount => _items.fold(0, (total, item) => total + item.quantity);

  /// Total before tax
  double get subtotal {
    double total = 0.0;
    for (var item in _items) {
      total += (item.price * item.quantity);
    }
    return total;
  }

  /// VAT (12%)
  double get vat => subtotal * 0.12;

  /// Total including VAT
  double get totalPriceWithVat => subtotal + vat;

  /// -----------------------------
  /// Empty constructor (stuck splash fix)
  /// -----------------------------
  CartProvider() {
    debugPrint('CartProvider created.');
  }

  /// -----------------------------
  /// Public method to initialize auth listener
  /// -----------------------------
  void initializeAuthListener() {
    debugPrint('CartProvider auth listener initialized');
    _authSubscription = _auth.authStateChanges().listen((User? user) {
      if (user == null) {
        debugPrint('User logged out, clearing cart.');
        _userId = null;
        _items = [];
      } else {
        debugPrint('User logged in: ${user.uid}. Fetching cart...');
        _userId = user.uid;
        _fetchCart();
      }
      notifyListeners();
    });
  }

  /// -----------------------------
  /// Add item to cart with quantity
  /// -----------------------------
  void addItem(String id, String name, double price, int quantity) {
    var index = _items.indexWhere((item) => item.id == id);
    if (index != -1) {
      _items[index].quantity += quantity;
    } else {
      _items.add(CartItem(
        id: id,
        name: name,
        price: price,
        quantity: quantity,
      ));
    }
    _saveCart();
    notifyListeners();
  }

  /// -----------------------------
  /// Remove item from cart
  /// -----------------------------
  void removeItem(String id) {
    _items.removeWhere((item) => item.id == id);
    _saveCart();
    notifyListeners();
  }

  /// -----------------------------
  /// Decrease item quantity
  /// -----------------------------
  void decreaseItem(String id) {
    var index = _items.indexWhere((item) => item.id == id);
    if (index != -1) {
      if (_items[index].quantity > 1) {
        _items[index].quantity--;
      } else {
        _items.removeAt(index);
      }
      _saveCart();
      notifyListeners();
    }
  }

  /// -----------------------------
  /// Place order with VAT breakdown
  /// -----------------------------
  Future<void> placeOrder() async {
    if (_userId == null || _items.isEmpty) {
      throw Exception('Cart is empty or user is not logged in.');
    }

    try {
      final List<Map<String, dynamic>> cartData =
      _items.map((item) => item.toJson()).toList();

      // VAT & subtotal calculations
      final double sub = subtotal;
      final double v = vat;
      final double total = totalPriceWithVat;
      final int count = itemCount;

      await _firestore.collection('orders').add({
        'userId': _userId,
        'items': cartData,
        'subtotal': sub,
        'vat': v,
        'totalPrice': total,
        'itemCount': count,
        'status': 'Pending',
        'createdAt': FieldValue.serverTimestamp(),
      });

      debugPrint('Order placed successfully.');
      // Note: clearCart() should be called separately from UI after success
    } catch (e) {
      debugPrint('Error placing order: $e');
      rethrow;
    }
  }

  /// -----------------------------
  /// Clear cart (local + Firestore)
  /// -----------------------------
  Future<void> clearCart() async {
    _items = [];

    if (_userId != null) {
      try {
        await _firestore.collection('userCarts').doc(_userId).set({
          'cartItems': [],
        });
        debugPrint('Firestore cart cleared.');
      } catch (e) {
        debugPrint('Error clearing Firestore cart: $e');
      }
    }

    notifyListeners();
  }

  /// -----------------------------
  /// Fetch cart from Firestore
  /// -----------------------------
  Future<void> _fetchCart() async {
    if (_userId == null) return;

    try {
      final doc =
      await _firestore.collection('userCarts').doc(_userId).get();

      if (doc.exists && doc.data()?['cartItems'] != null) {
        final List<dynamic> cartData = doc.data()!['cartItems'];
        _items = cartData.map((item) => CartItem.fromJson(item)).toList();
        debugPrint('Cart fetched successfully: ${_items.length} items');
      } else {
        _items = [];
      }
    } catch (e) {
      debugPrint('Error fetching cart: $e');
      _items = [];
    }

    notifyListeners();
  }

  /// -----------------------------
  /// Save cart to Firestore
  /// -----------------------------
  Future<void> _saveCart() async {
    if (_userId == null) return;

    try {
      final List<Map<String, dynamic>> cartData =
      _items.map((item) => item.toJson()).toList();

      await _firestore.collection('userCarts').doc(_userId).set({
        'cartItems': cartData,
      });

      debugPrint('Cart saved to Firestore');
    } catch (e) {
      debugPrint('Error saving cart: $e');
    }
  }

  /// -----------------------------
  /// Dispose
  /// -----------------------------
  @override
  void dispose() {
    _authSubscription?.cancel();
    super.dispose();
  }
}
