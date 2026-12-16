from pathlib import Path

p = Path("lib/main.dart")
s = p.read_text()

# Preserve the product's own motion/animation implementation. This build helper
# must never flatten the welcome hero or replace animated backgrounds.
if "WelcomeMarketplaceHero(" not in s:
    raise SystemExit("Welcome hero is missing; refusing to build a degraded home screen.")

if "TanzaniaFlagBackgroundPainter" not in s:
    raise SystemExit("Tanzania marketplace background is missing.")

promo = "    SliverToBoxAdapter(child:MarketplacePromoBanner(language:appLanguage,onTap:(index)=>_handlePromoAction(index))),\\n"
header = "    SliverToBoxAdapter(child:_header()),\\n"
if "MarketplacePromoBanner(language:appLanguage" not in s:
    if header not in s:
        raise SystemExit("Could not locate the home header for the promotional banner.")
    s = s.replace(header, header + promo, 1)

p.write_text(s)
print("Preserved SokoLink motion design and verified the promotional banner.")
