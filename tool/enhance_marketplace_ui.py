from pathlib import Path
p = Path("lib/main.dart")
s = p.read_text()
if "import 'marketplace_motion.dart';" not in s:
    marker = "import 'seller_rating_page.dart';"
    if marker not in s: raise SystemExit("Could not locate imports")
    s = s.replace(marker, marker + "\nimport 'marketplace_motion.dart';", 1)
# Keep the user's selected professional static background. Do not replace it with an animated backdrop.
static_bg = "Positioned.fill(child:CustomPaint(painter:TanzaniaFlagBackgroundPainter(backgroundStyle))),"
if static_bg not in s:
    raise SystemExit("Expected the selected static Tanzania background; refusing to inject animation.")
promo = "    SliverToBoxAdapter(child:MarketplacePromoBanner(language:appLanguage,onTap:()=>_requestSuperSellerMembership())),\n"
header = "    SliverToBoxAdapter(child:_header()),\n"
start_marker = "    SliverToBoxAdapter(child:Padding(padding:const EdgeInsets.symmetric(horizontal:20),child:Container(padding:const EdgeInsets.all(20),"
end_marker = "    SliverToBoxAdapter(child:SizedBox(height:76"
if "AnimatedWelcomeMarketplaceHero(" not in s:
    start = s.find(start_marker)
    end = s.find(end_marker, start + 1)
    if start < 0 or end < 0:
        raise SystemExit("Could not locate static welcome hero for animated replacement")
    s = s[:start] + "    SliverToBoxAdapter(child:AnimatedWelcomeMarketplaceHero(onTap:()=>_requestSuperSellerMembership())),\n" + s[end:]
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
print("SokoLink marketplace enhancements applied while preserving the static professional background.")
