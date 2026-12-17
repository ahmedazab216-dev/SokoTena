from pathlib import Path

source = Path("lib/main.dart").read_text()

# Validate the approved original coin intro and core marketplace surfaces.
# This is a read-only release check: it must never rewrite or replace UI.
required = (
    "WelcomeMarketplaceHero(",
    "MarketplacePromoBanner(",
    "TanzaniaFlagBackgroundPainter",
    "SokoLinkSplashGate",
    "sokolink_coin_sound_enabled",
    "_buildCoinWave()",
)
missing = [token for token in required if token not in source]
if missing:
    raise SystemExit("Missing required SokoLink UI components: " + ", ".join(missing))

if "SokoLinkBrandLoop" in source:
    raise SystemExit("Rejected rhinoceros brand loop is still present in the release candidate.")

print("Verified welcome hero, promo banner, Tanzania background and approved original coin intro; source left unchanged.")
