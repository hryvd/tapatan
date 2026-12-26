import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/user_provider.dart';
import '../ui/motion.dart';
import '../ui/shipbits_icons.dart';
import '../ui/shipbits_ui.dart';
import '../ui/tokens.dart';
import '../ui/widgets.dart';
import '../utils/lucide_icons.dart';

class SarEProduct {
  final String id;
  final String name;
  final String unit;
  final IconData icon;
  final Color iconBg;
  final Color iconFg;
  final double price;
  final int stock;
  final String category;

  const SarEProduct({
    required this.id,
    required this.name,
    required this.unit,
    required this.icon,
    required this.iconBg,
    required this.iconFg,
    required this.price,
    required this.stock,
    required this.category,
  });
}

final kSarEProducts = [
  SarEProduct(
    id: 'p1',
    name: 'Nescafé 3-in-1',
    unit: '20g Sachet',
    icon: LucideIcons.coffeeCup,
    iconBg: T.tealPale,
    iconFg: T.teal,
    price: 9,
    stock: 40,
    category: 'Snacks & Drinks',
  ),
  SarEProduct(
    id: 'p2',
    name: 'Piattos Cheese',
    unit: '85g Pack',
    icon: LucideIcons.snackRing,
    iconBg: T.amberPale,
    iconFg: T.amberText,
    price: 25,
    stock: 18,
    category: 'Snacks & Drinks',
  ),
  SarEProduct(
    id: 'p3',
    name: 'Coke Mismo',
    unit: '295ml Bottle',
    icon: LucideIcons.sodaCup,
    iconBg: T.skyPale,
    iconFg: T.skyDeep,
    price: 22,
    stock: 6,
    category: 'Snacks & Drinks',
  ),
  SarEProduct(
    id: 'p4',
    name: 'Skyflakes',
    unit: '10s Pack',
    icon: LucideIcons.biscuit,
    iconBg: T.cyanPale,
    iconFg: T.cyan600,
    price: 8,
    stock: 30,
    category: 'Snacks & Drinks',
  ),
  SarEProduct(
    id: 'p5',
    name: 'Jasmine Rice 1kg',
    unit: '1 kg Sack',
    icon: LucideIcons.grainBag,
    iconBg: T.emeraldPale,
    iconFg: T.emeraldText,
    price: 58,
    stock: 12,
    category: 'Pantry',
  ),
  SarEProduct(
    id: 'p6',
    name: 'Itlog (6 pcs)',
    unit: '6 pcs Tray',
    icon: LucideIcons.dishPlate,
    iconBg: T.bluePale,
    iconFg: T.blueText,
    price: 54,
    stock: 4,
    category: 'Pantry',
  ),
  SarEProduct(
    id: 'p7',
    name: 'Lucky Me Pancit',
    unit: 'Instant Pack',
    icon: LucideIcons.noodleBowl,
    iconBg: T.tealPale,
    iconFg: T.tealPressed,
    price: 16,
    stock: 50,
    category: 'Pantry',
  ),
  SarEProduct(
    id: 'p8',
    name: 'Datu Puti Suka',
    unit: '385ml Cane',
    icon: LucideIcons.sauceBottle,
    iconBg: Color(0xFFE0E7FF),
    iconFg: Color(0xFF4338CA),
    price: 19,
    stock: 14,
    category: 'Pantry',
  ),
  SarEProduct(
    id: 'p9',
    name: 'Globe Load ₱50',
    unit: 'Prepaid eLoad',
    icon: LucideIcons.simLoad,
    iconBg: T.skyPale,
    iconFg: T.skyText,
    price: 50,
    stock: 99,
    category: 'Load & Bills',
  ),
  SarEProduct(
    id: 'p10',
    name: 'Meralco Bill Pay',
    unit: 'Electric Utility',
    icon: LucideIcons.utilityBolt,
    iconBg: T.tealPale,
    iconFg: T.teal,
    price: 100,
    stock: 99,
    category: 'Load & Bills',
  ),
];

const kSarEStores = [
  "Aling Nena's Sari-Sari",
  'Campus Coop',
  'Tapat Express',
  'Mercy Mini Mart',
];

const _storeMeta = [
  (name: "Aling Nena's Sari-Sari", dist: '120 m', m: 120, lacks: {'p9', 'p10', 'p8'}),
  (name: 'Campus Coop', dist: '350 m', m: 350, lacks: {'p6', 'p8'}),
  (name: 'Tapat Express', dist: '600 m', m: 600, lacks: <String>{}),
  (name: 'Mercy Mini Mart', dist: '900 m', m: 900, lacks: {'p1', 'p5', 'p9'}),
];

const kSarECategories = [
  'All',
  'Snacks & Drinks',
  'Pantry',
  'Load & Bills',
];

class SarEScreen extends ConsumerStatefulWidget {
  final VoidCallback onNavigateHome;
  final VoidCallback? onCheckoutWithCard;

  const SarEScreen({
    super.key,
    required this.onNavigateHome,
    this.onCheckoutWithCard,
  });

  @override
  ConsumerState<SarEScreen> createState() => _SarEScreenState();
}

class _SarEScreenState extends ConsumerState<SarEScreen> {
  final Map<String, int> _cart = {};
  final TextEditingController _searchCtrl = TextEditingController();
  int _selectedStore = 2; // Tapat Express
  String _selectedCategory = 'All';
  bool _menuOpen = false;
  bool _finderOpen = false;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  int get _cartItemCount => _cart.values.fold(0, (a, b) => a + b);

  double get _cartTotal {
    double total = 0;
    _cart.forEach((id, qty) {
      final p = kSarEProducts.firstWhere((item) => item.id == id);
      total += p.price * qty;
    });
    return total;
  }

  bool _sells(int storeIndex, String productId) =>
      !_storeMeta[storeIndex].lacks.contains(productId);

  void _modifyQty(String id, int delta) {
    final current = _cart[id] ?? 0;
    final next = current + delta;
    setState(() {
      if (next <= 0) {
        _cart.remove(id);
      } else {
        _cart[id] = next;
      }
    });
  }

  void _checkout() {
    if (_cartItemCount == 0) return;

    final items = _cart.entries.map((e) {
      final p = kSarEProducts.firstWhere((item) => item.id == e.key);
      return SarECartItem(name: p.name, price: p.price, qty: e.value);
    }).toList();

    final order = SarEPendingOrder(
      orderId: 'SARE-${DateTime.now().millisecondsSinceEpoch}',
      merchant: kSarEStores[_selectedStore],
      items: items,
      totalAmount: _cartTotal,
    );

    ref.read(userProvider.notifier).setSarEOrder(order);

    setState(() {
      _cart.clear();
      _menuOpen = false;
    });

    if (widget.onCheckoutWithCard != null) {
      widget.onCheckoutWithCard!();
    } else {
      widget.onNavigateHome();
    }
  }

  @override
  Widget build(BuildContext context) {
    final term = _searchCtrl.text.trim().toLowerCase();
    final filtered = kSarEProducts.where((p) {
      final catOk = _selectedCategory == 'All' || p.category == _selectedCategory;
      final qOk = term.isEmpty || p.name.toLowerCase().contains(term);
      return catOk && qOk;
    }).toList();

    final fromCart = _cartItemCount > 0;
    final neededIds = fromCart
        ? _cart.keys.toList()
        : (term.isNotEmpty
            ? kSarEProducts
                .where((p) => p.name.toLowerCase().contains(term))
                .map((p) => p.id)
                .toList()
            : <String>[]);

    final ranked = <({
      int idx,
      String name,
      String dist,
      int m,
      int have,
      bool full,
      List<String> missing,
    })>[];
    for (var i = 0; i < _storeMeta.length; i++) {
      final s = _storeMeta[i];
      final have = neededIds.where((id) => _sells(i, id)).length;
      if (have == 0) continue;
      final missing = neededIds
          .where((id) => !_sells(i, id))
          .map((id) => kSarEProducts.firstWhere((p) => p.id == id).name)
          .toList();
      ranked.add((
        idx: i,
        name: s.name,
        dist: s.dist,
        m: s.m,
        have: have,
        full: neededIds.isNotEmpty && have == neededIds.length,
        missing: missing,
      ));
    }
    ranked.sort((a, b) {
      if (a.full != b.full) return a.full ? -1 : 1;
      if (a.have != b.have) return b.have.compareTo(a.have);
      return a.m.compareTo(b.m);
    });
    final bestFull = ranked.any((r) => r.full);

    return SafeArea(
      bottom: false,
      child: Stack(
        children: [
          ListView(
            physics: const BouncingScrollPhysics(),
            padding: EdgeInsets.fromLTRB(
              20,
              10,
              20,
              T.navBottomPad + (_cartItemCount > 0 ? 116 : 16),
            ),
            children: [
              // Store Header + Basket Badge
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        PressScale(
                          onTap: () => setState(() => _menuOpen = !_menuOpen),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Flexible(
                                child: Text(
                                  kSarEStores[_selectedStore],
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: T.text(20, w: T.w800),
                                ),
                              ),
                              const SizedBox(width: 4),
                              Icon(
                                _menuOpen
                                    ? LucideIcons.chevronUp
                                    : LucideIcons.chevronDown,
                                size: 16,
                                color: T.inkMuted,
                              ),
                            ],
                          ),
                        ),
                        Text(
                          '${_storeMeta[_selectedStore].dist} away',
                          style: T.text(12, color: T.inkMuted),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Glass(
                        kind: GlassKind.pill,
                        width: 44,
                        height: 44,
                        child: Center(
                          child: ShipbitsMonoIcon(
                            name: MonoIconName.package,
                            size: 20,
                            active: _cartItemCount > 0,
                            primaryColor: T.teal,
                            accentColor: T.tealMint,
                          ),
                        ),
                      ),
                      if (_cartItemCount > 0)
                        Positioned(
                          top: -4,
                          right: -4,
                          child: Container(
                            constraints: const BoxConstraints(minWidth: 20),
                            height: 20,
                            padding:
                                const EdgeInsets.symmetric(horizontal: 5),
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: T.teal,
                              borderRadius: BorderRadius.circular(99),
                              boxShadow: T.pillShadow,
                            ),
                            child: Text(
                              '$_cartItemCount',
                              style: T.text(11,
                                  w: T.w800, color: Colors.white),
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),

              ShipbitsSmoothAccordion(
                expanded: _menuOpen,
                child: Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Glass(
                    kind: GlassKind.strong,
                    radius: 20,
                    padding: const EdgeInsets.all(6),
                    child: Column(
                      children: [
                        for (var i = 0; i < _storeMeta.length; i++)
                          InkWell(
                            borderRadius: BorderRadius.circular(14),
                            onTap: () => setState(() {
                              _selectedStore = i;
                              _menuOpen = false;
                            }),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 12, vertical: 10),
                              decoration: BoxDecoration(
                                color: _selectedStore == i
                                    ? T.op(T.tealPale, .65)
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    _storeMeta[i].name,
                                    style: T.text(
                                      13,
                                      w: _selectedStore == i ? T.w700 : T.w500,
                                      color: _selectedStore == i
                                          ? T.tealPressed
                                          : T.ink,
                                    ),
                                  ),
                                  Text(
                                    _storeMeta[i].dist,
                                    style: T.text(11, color: T.inkSubtle),
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),

              // Search Pill + Liquid Find Store Button
              Row(
                children: [
                  Expanded(
                    child: Glass(
                      kind: GlassKind.pill,
                      height: 44,
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      child: Row(
                        children: [
                          ShipbitsMonoIcon(
                            name: MonoIconName.search,
                            size: 16,
                            active: term.isNotEmpty,
                            primaryColor: T.inkSubtle,
                            accentColor: T.inkFaint,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: TextField(
                              controller: _searchCtrl,
                              onChanged: (_) => setState(() {}),
                              style: T.text(14),
                              decoration: InputDecoration(
                                isCollapsed: true,
                                border: InputBorder.none,
                                hintText: 'Search items',
                                hintStyle: T.text(14, color: T.inkFaint),
                              ),
                            ),
                          ),
                          if (term.isNotEmpty)
                            GestureDetector(
                              onTap: () => setState(() => _searchCtrl.clear()),
                              child: Icon(LucideIcons.x,
                                  size: 16, color: T.inkSubtle),
                            ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  PressScale(
                    onTap: () => setState(() => _finderOpen = !_finderOpen),
                    child: Container(
                      height: 44,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      decoration: BoxDecoration(
                        gradient: T.btnLiquidGradient,
                        borderRadius: BorderRadius.circular(99),
                        boxShadow: T.btnShadow,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          ShipbitsMonoIcon(
                            name: MonoIconName.compass,
                            size: 16,
                            active: _finderOpen,
                            primaryColor: Colors.white,
                            accentColor: T.tealMint,
                          ),
                          const SizedBox(width: 6),
                          Text('Find store',
                              style: T.text(13,
                                  w: T.w700, color: Colors.white)),
                        ],
                      ),
                    ),
                  ),
                ],
              ),

              if (_finderOpen) ...[
                const SizedBox(height: 12),
                Glass(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        neededIds.isEmpty
                            ? 'Nearby stores'
                            : fromCart
                                ? 'Stores with your ${neededIds.length} item${neededIds.length > 1 ? 's' : ''}'
                                : 'Stores selling "${_searchCtrl.text.trim()}"',
                        style: T.text(13, w: T.w700),
                      ),
                      const SizedBox(height: 6),
                      if (neededIds.isEmpty)
                        Text(
                          'Add items to your basket or type what you need, and we will find a store that has it.',
                          style: T.text(12, color: T.inkMuted),
                        )
                      else if (ranked.isEmpty)
                        Text(
                          'No nearby store has this item.',
                          style: T.text(12, color: T.inkMuted),
                        )
                      else ...[
                        if (!bestFull && neededIds.length > 1)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 6),
                            child: Text(
                              'No single store has everything. Closest matches:',
                              style: T.text(11,
                                  w: T.w600, color: T.amberText),
                            ),
                          ),
                        for (final s in ranked)
                          Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: PressScale(
                              onTap: () => setState(() {
                                _selectedStore = s.idx;
                                _finderOpen = false;
                              }),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 12, vertical: 10),
                                decoration: BoxDecoration(
                                  color: _selectedStore == s.idx
                                      ? T.op(T.tealPale, .7)
                                      : T.inputFill,
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(
                                    color: _selectedStore == s.idx
                                        ? T.op(T.tealBright, .35)
                                        : Colors.transparent,
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 32,
                                      height: 32,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: s.full ? T.teal : T.card,
                                      ),
                                      child: Icon(
                                        s.full
                                            ? LucideIcons.check
                                            : LucideIcons.mapPin,
                                        size: 16,
                                        color: s.full
                                            ? Colors.white
                                            : T.inkMuted,
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(s.name,
                                              style: T.text(13, w: T.w700)),
                                          Text(
                                            s.full
                                                ? (neededIds.length > 1
                                                    ? 'Has all items'
                                                    : 'In stock')
                                                : 'Missing ${s.missing.join(', ')}',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: T.text(11,
                                                color: T.inkMuted),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Text(
                                      s.dist,
                                      style: T.text(12,
                                          w: T.w600, color: T.inkMuted),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                      ],
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 12),

              // Category Tabs + Product Grid (progressive skeleton -> fade reveal)
              StaggerReveal(
                index: 1,
                placeholderHeight: 280,
                placeholderRadius: 22,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ShipbitsGooTabs(
                      labels: kSarECategories,
                      selectedIndex:
                          math.max(0, kSarECategories.indexOf(_selectedCategory)),
                      onChanged: (i) =>
                          setState(() => _selectedCategory = kSarECategories[i]),
                    ),
                    const SizedBox(height: 14),

                    if (filtered.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 40),
                        child: Center(
                          child: Text(
                            'No items match "${_searchCtrl.text.trim()}"',
                            style: T.text(13, color: T.inkSubtle),
                          ),
                        ),
                      )
                    else
                      GridView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                          mainAxisSpacing: 12,
                          crossAxisSpacing: 12,
                          childAspectRatio: 0.78,
                        ),
                        itemCount: filtered.length,
                        itemBuilder: (_, i) {
                          final p = filtered[i];
                          final qty = _cart[p.id] ?? 0;
                          final here = _sells(_selectedStore, p.id);
                          return Opacity(
                            opacity: here ? 1.0 : 0.48,
                            child: Glass(
                              padding: const EdgeInsets.all(14),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Container(
                                        width: 44,
                                        height: 44,
                                        decoration: BoxDecoration(
                                          color: p.iconBg,
                                          borderRadius:
                                              BorderRadius.circular(14),
                                        ),
                                        child: Icon(p.icon,
                                            color: p.iconFg, size: 22),
                                      ),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 8, vertical: 3),
                                        decoration: BoxDecoration(
                                          color:
                                              here ? T.inputFill : T.redPale,
                                          borderRadius:
                                              BorderRadius.circular(99),
                                        ),
                                        child: Text(
                                          here ? '${p.stock} left' : 'Out',
                                          style: T.text(
                                            10,
                                            w: T.w700,
                                            color:
                                                here ? T.inkMuted : T.red500,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 10),
                                  Text(
                                    p.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: T.text(13.5, w: T.w700),
                                  ),
                                  Text(
                                    p.unit,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: T.text(11, color: T.inkSubtle),
                                  ),
                                  const Spacer(),
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text(
                                        '₱${p.price.toStringAsFixed(0)}',
                                        style: T.text(16, w: T.w800),
                                      ),
                                      if (!here)
                                        Text('N/A',
                                            style:
                                                T.text(11, color: T.inkFaint))
                                      else if (qty == 0)
                                        PressScale(
                                          onTap: () => _modifyQty(p.id, 1),
                                          child: Container(
                                            width: 32,
                                            height: 32,
                                            decoration: BoxDecoration(
                                              gradient: T.btnLiquidGradient,
                                              shape: BoxShape.circle,
                                              boxShadow: T.pillShadow,
                                            ),
                                            child: const Icon(LucideIcons.plus,
                                                size: 16, color: Colors.white),
                                          ),
                                        )
                                      else
                                        Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            _qtyBtn(LucideIcons.minus,
                                                () => _modifyQty(p.id, -1)),
                                            Padding(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                      horizontal: 8),
                                              child: Text('$qty',
                                                  style: T.text(13, w: T.w800)),
                                            ),
                                            _qtyBtn(LucideIcons.plus,
                                                () => _modifyQty(p.id, 1)),
                                          ],
                                        ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                  ],
                ),
              ),
            ],
          ),

          // Sticky Cart Dock
          if (_cartItemCount > 0)
            Positioned(
              left: 20,
              right: 20,
              bottom: 92,
              child: SafeArea(
                top: false,
                child: Glass(
                  kind: GlassKind.strong,
                  radius: 26,
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            '$_cartItemCount item${_cartItemCount > 1 ? 's' : ''} · ${kSarEStores[_selectedStore]}',
                            style: T.text(12, w: T.w600, color: T.inkMuted),
                          ),
                          Text(
                            '₱${_cartTotal.toStringAsFixed(2)}',
                            style: T.text(17, w: T.w800, color: T.teal),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      SlideToConfirm(
                        label:
                            'Slide to Pay ₱${_cartTotal.toStringAsFixed(0)}',
                        onConfirm: _checkout,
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

  Widget _qtyBtn(IconData icon, VoidCallback onTap) => PressScale(
        onTap: onTap,
        child: Container(
          width: 26,
          height: 26,
          decoration: BoxDecoration(
            color: T.inputFill,
            shape: BoxShape.circle,
          ),
          child: Icon(icon, size: 14, color: T.ink),
        ),
      );
}
