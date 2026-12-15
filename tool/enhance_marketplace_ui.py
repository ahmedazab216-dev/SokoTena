from pathlib import Path

p = Path("lib/main.dart")
s = p.read_text()

# Keep the requested static yellow/ivory/sage background and static home hero.
static_bg = "Positioned.fill(child:CustomPaint(painter:TanzaniaFlagBackgroundPainter(backgroundStyle))),"
if static_bg not in s:
    raise SystemExit("Expected the selected static Tanzania background; refusing to inject animation.")

if "WelcomeMarketplaceHero(" not in s:
    raise SystemExit("Expected the static marketplace hero; refusing to inject animated content.")

promo = "    SliverToBoxAdapter(child:MarketplacePromoBanner(language:appLanguage,onTap:(index)=>_handlePromoAction(index))),\n"
header = "    SliverToBoxAdapter(child:_header()),\n"
if "MarketplacePromoBanner(language:appLanguage" not in s:
    if header not in s:
        raise SystemExit("Could not locate home header for the static promotional banner.")
    s = s.replace(header, header + promo, 1)

# Do not add animated backdrops, rotating heroes, auto-playing media, or moving decorations.
p.write_text(s)
print("Verified static marketplace background and hero; no animated backdrop was injected.")
