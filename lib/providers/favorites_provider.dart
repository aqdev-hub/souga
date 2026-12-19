// lib/providers/favorites_provider.dart

import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class FavoritesProvider extends ChangeNotifier {
  final FirebaseFirestore _fs = FirebaseFirestore.instance;

  // مفاتيح Firestore
  // المفضلة: favorites/{uid}_{productId}
  // الإعجابات: likes/{uid}_{productId}

  // ─── مفضلة الزائر (محلية) ─────────────────────────────
  // تُحفظ في SharedPreferences وتُرفع لحساب المستخدم عند تسجيل الدخول
  // عبر syncGuestToUser. الإعجابات تبقى للمسجّلين فقط.
  static const String _guestKey = 'souga_guest_favorites_v1';
  final Map<String, Map<String, dynamic>> _guestFavs = {};
  final StreamController<void> _guestChanged = StreamController<void>.broadcast();
  bool _guestLoaded = false;

  Future<void> _loadGuest() async {
    if (_guestLoaded) return;
    _guestLoaded = true;
    try {
      final raw = (await SharedPreferences.getInstance()).getString(_guestKey);
      if (raw != null) {
        for (final e in (jsonDecode(raw) as List)) {
          final m = Map<String, dynamic>.from(e as Map);
          _guestFavs[m['productId'] as String] = m;
        }
      }
    } catch (_) {}
  }

  Future<void> _saveGuest() async {
    try {
      (await SharedPreferences.getInstance())
          .setString(_guestKey, jsonEncode(_guestFavs.values.toList()));
    } catch (_) {}
  }

  Stream<T> _guestStream<T>(T Function() read) async* {
    await _loadGuest();
    yield read();
    await for (final _ in _guestChanged.stream) { yield read(); }
  }

  /// يرفع مفضلة الزائر لحساب المستخدم ثم يفرّغها (تُستدعى بعد نجاح الدخول).
  Future<void> syncGuestToUser(String uid) async {
    if (uid == 'guest') return;
    await _loadGuest();
    if (_guestFavs.isEmpty) return;
    final items = _guestFavs.values.toList();
    _guestFavs.clear();
    await _saveGuest();
    for (final m in items) {
      try {
        await _fs.collection('favorites').doc(_favDocId(uid, m['productId'] as String)).set({
          'userId': uid,
          'productId': m['productId'],
          'productName': m['productName'] ?? '',
          'productImage': m['productImage'] ?? '',
          'createdAt': DateTime.now(),
        });
      } catch (_) {}
    }
    _guestChanged.add(null);
  }

  String _favDocId(String uid, String productId) => '${uid}__$productId';

  // ─── المفضلة ──────────────────────────────────────────

  /// هل المنتج في المفضلة؟
  Stream<bool> isFavoriteStream(String uid, String productId) {
    if (uid == 'guest') return _guestStream(() => _guestFavs.containsKey(productId));
    return _fs
        .collection('favorites')
        .doc(_favDocId(uid, productId))
        .snapshots()
        .map((doc) => doc.exists);
  }

  /// جلب كل المنتجات المفضلة للمستخدم
  Stream<List<String>> favoritesStream(String uid) {
    if (uid == 'guest') return _guestStream(() => _guestFavs.keys.toList());
    return _fs
        .collection('favorites')
        .where('userId', isEqualTo: uid)
        .snapshots()
        .map((snap) => snap.docs.map((d) => d.data()['productId'] as String).toList());
  }

  /// تبديل حالة المفضلة (إضافة/حذف)
  Future<void> toggleFavorite({
    required String uid,
    required String productId,
    required String productName,
    required String productImage,
  }) async {
    if (uid == 'guest') {
      await _loadGuest();
      if (_guestFavs.remove(productId) == null) {
        _guestFavs[productId] = {
          'productId': productId, 'productName': productName, 'productImage': productImage,
        };
      }
      await _saveGuest();
      _guestChanged.add(null);
      notifyListeners();
      return;
    }
    final docRef = _fs.collection('favorites').doc(_favDocId(uid, productId));
    final doc = await docRef.get();
    if (doc.exists) {
      await docRef.delete();
    } else {
      await docRef.set({
        'userId': uid,
        'productId': productId,
        'productName': productName,
        'productImage': productImage,
        'createdAt': DateTime.now(),
      });
    }
    notifyListeners();
  }

  // ─── الإعجابات ────────────────────────────────────────

  /// عدد الإعجابات لمنتج معين
  Stream<int> likesCountStream(String productId) {
    return _fs
        .collection('likes')
        .where('productId', isEqualTo: productId)
        .snapshots()
        .map((snap) => snap.docs.length);
  }

  /// هل المستخدم أعجب بهذا المنتج؟
  Stream<bool> isLikedStream(String uid, String productId) {
    if (uid == 'guest') return Stream.value(false);
    return _fs
        .collection('likes')
        .doc(_favDocId(uid, productId))
        .snapshots()
        .map((doc) => doc.exists);
  }

  /// تبديل الإعجاب
  Future<void> toggleLike({required String uid, required String productId}) async {
    if (uid == 'guest') return;
    final docRef = _fs.collection('likes').doc(_favDocId(uid, productId));
    final doc = await docRef.get();
    if (doc.exists) {
      await docRef.delete();
    } else {
      await docRef.set({
        'userId': uid,
        'productId': productId,
        'createdAt': DateTime.now(),
      });
    }
    notifyListeners();
  }
}
