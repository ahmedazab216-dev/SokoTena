from pathlib import Path
p = Path("lib/main.dart")
s = p.read_text()
if "import 'marketplace_motion.dart';" not in s:
    marker = "import 'seller_rating_page.dart';"
    if marker not in s: raise SystemExit("Could not locate imports")
    s = s.replace(marker, marker + "\nimport 'marketplace_motion.dart';", 1)
old_bg = "Positioned.fill(child:CustomPaint(painter:TanzaniaFlagBackgroundPainter(backgroundStyle))),"
new_bg = "Positioned.fill(child:AnimatedMarketBackdrop(style:backgroundStyle)),"
if old_bg in s: s = s.replace(old_bg, new_bg, 1)
elif new_bg not in s: raise SystemExit("Could not locate home background")
search_marker = "    SliverToBoxAdapter(child:Padding(padding:const EdgeInsets.symmetric(horizontal:20),child:Container(padding:const EdgeInsets.all(20),"
if "MarketplacePromoBanner(language:appLanguage" not in s:
    if search_marker not in s: raise SystemExit("Could not locate shop welcome card")
    s = s.replace(search_marker, "    SliverToBoxAdapter(child:MarketplacePromoBanner(language:appLanguage,onTap:()=>setState(()=>tab=4))),\n" + search_marker, 1)
popular_marker = "    SliverToBoxAdapter(child:Padding(padding:const EdgeInsets.fromLTRB(20,18,20,12),child:Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:["
if "_marketProductTicker())," not in s:
    if popular_marker not in s: raise SystemExit("Could not locate popular products")
    s = s.replace(popular_marker, "    SliverToBoxAdapter(child:_marketProductTicker()),\n" + popular_marker, 1)
method_marker = "  Widget _productVisual(Product p) {"
method = """  Widget _marketProductTicker() => Padding(
    padding: const EdgeInsets.fromLTRB(20, 2, 20, 10),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        const Icon(Icons.local_fire_department_rounded, color: Color(0xFFE58A22), size: 19),
        const SizedBox(width: 6),
        Text(tr('Discover products'), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: ink)),
        const Spacer(),
        Text(tr('Tap to view'), style: const TextStyle(fontSize: 10, color: Colors.black54)),
      ]),
      const SizedBox(height: 9),
      SizedBox(height: 132, child: ListView.separated(
        scrollDirection: Axis.horizontal, itemCount: shown.take(10).length,
        separatorBuilder: (_, __) => const SizedBox(width: 10),
        itemBuilder: (context, index) {
          final p = shown[index];
          return InkWell(onTap: () => _details(p), borderRadius: BorderRadius.circular(14),
            child: Container(width: 112, padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFFE4EAF3)),
                boxShadow: [BoxShadow(color: ink.withOpacity(.045), blurRadius: 8, offset: const Offset(0, 3))]),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(child: ClipRRect(borderRadius: BorderRadius.circular(9), child: SizedBox(width: double.infinity, child: _productVisual(p)))),
                const SizedBox(height: 5),
                Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: ink)),
                Text('$currencyCode ${money(priceOf(p))}', maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w900, color: green)),
              ]),
            ),
          );
        },
      )),
    ]),
  );

"""
if "_marketProductTicker() =>" not in s:
    if method_marker not in s: raise SystemExit("Could not locate product visual method")
    s = s.replace(method_marker, method + method_marker, 1)
p.write_text(s)
print("SokoLink animated marketplace UI patch applied.")
