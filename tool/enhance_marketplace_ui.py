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
promo = "    SliverToBoxAdapter(child:MarketplacePromoBanner(language:appLanguage,onTap:()=>setState(()=>tab=4))),\n"
header = "    SliverToBoxAdapter(child:_header()),\n"
if "MarketplacePromoBanner(language:appLanguage" not in s:
    if header not in s: raise SystemExit("Could not locate home header for promotional banner")
    s = s.replace(header, header + promo, 1)
ticker_marker = "    SliverToBoxAdapter(child:Padding(padding:const EdgeInsets.fromLTRB(20,18,20,12),child:Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:["
showcase = """    SliverToBoxAdapter(child:MarketplaceMediaShowcase(
      items:shown.take(8).map((p)=>MarketplaceMediaItem(
        name:p.name,
        price:'$currencyCode '+money(priceOf(p)),
        imagePaths:p.imagePaths.isNotEmpty?p.imagePaths:(p.imagePath==null?<String>[]:[p.imagePath!]),
        imageUrls:p.imageUrls.isNotEmpty?p.imageUrls:(p.imageUrl==null?<String>[]:[p.imageUrl!]),
        videoUrl:p.videoUrl,
      )).toList(),
      onTap:()=>_details(shown.take(8).toList()[0]),
    )),
"""
if "MarketplaceMediaShowcase(" not in s:
    if ticker_marker not in s: raise SystemExit("Could not locate popular products section for media showcase")
    s = s.replace(ticker_marker, showcase + ticker_marker, 1)
p.write_text(s)
print("SokoLink motion, media showcase and promotional banner patch applied.")
