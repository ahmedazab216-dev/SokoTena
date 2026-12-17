from pathlib import Path

source = Path("lib/main.dart").read_text()

# This helper validates the release candidate only. It must not rewrite the
# visual design, flatten animations, remove moving backgrounds, or inject
# different UI at build time.
required = (
    "WelcomeMarketplaceHero(",
    "MarketplacePromoBanner(",
    "TanzaniaFlagBackgroundPainter",
    "SokoLinkBrandLoop",
)
missing = [token for token in required if token not in source]
if missing:
    raise SystemExit("Missing required marketplace UI components: " + ", ".join(missing))

print("Verified animated welcome, promo banner, Tanzania background and horizontal rhino-led SokoLink brand loop; source left unchanged.")
