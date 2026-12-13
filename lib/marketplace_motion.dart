import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';

const _marketInk = Color(0xFF102544);
const _marketBlue = Color(0xFF1769E0);
const _marketSky = Color(0xFF0EA5E9);
const _marketGold = Color(0xFFF2C66D);

class AnimatedMarketBackdrop extends StatefulWidget {
  final int style;
  const AnimatedMarketBackdrop({super.key, this.style = 0});
  @override State<AnimatedMarketBackdrop> createState() => _AnimatedMarketBackdropState();
}
class _AnimatedMarketBackdropState extends State<AnimatedMarketBackdrop> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  @override void initState() { super.initState(); _controller = AnimationController(vsync: this, duration: const Duration(seconds: 18))..repeat(); }
  @override void dispose() { _controller.dispose(); super.dispose(); }
  @override Widget build(BuildContext context) => AnimatedBuilder(
    animation: _controller,
    builder: (_, __) => CustomPaint(painter: _MarketBackdropPainter(_controller.value, widget.style), child: const SizedBox.expand()),
  );
}
class _MarketBackdropPainter extends CustomPainter {
  final double t; final int style;
  const _MarketBackdropPainter(this.t, this.style);
  @override void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(rect, Paint()..shader = const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight,
      colors: [Color(0xFFF4F8FF), Color(0xFFF9FCFF), Color(0xFFEEF7FF)]).createShader(rect));
    final phase = t * math.pi * 2;
    canvas.drawCircle(Offset(size.width * (.96 + .025 * math.sin(phase)), size.height * (.10 + .025 * math.cos(phase))),
      size.width * .43, Paint()..color = (style == 1 ? const Color(0xFF16A36A) : _marketBlue).withOpacity(.055));
    canvas.drawCircle(Offset(size.width * (.02 + .02 * math.cos(phase * .7)), size.height * (.88 + .025 * math.sin(phase * .7))),
      size.width * .37, Paint()..color = _marketSky.withOpacity(.055));
    final ribbon = Path()..moveTo(size.width * (.72 + .018 * math.sin(phase)), 0)..lineTo(size.width, 0)
      ..lineTo(size.width, size.height * .17)..lineTo(size.width * (.81 + .018 * math.sin(phase)), size.height * .24)..close();
    canvas.drawPath(ribbon, Paint()..color = _marketBlue.withOpacity(.035));
    final gold = Path()..moveTo(size.width * (.79 + .018 * math.sin(phase)), 0)..lineTo(size.width * (.85 + .018 * math.sin(phase)), 0)
      ..lineTo(size.width * .92, size.height * .19)..lineTo(size.width * .87, size.height * .21)..close();
    canvas.drawPath(gold, Paint()..color = _marketGold.withOpacity(.10));
  }
  @override bool shouldRepaint(covariant _MarketBackdropPainter old) => old.t != t || old.style != style;
}

class MarketplacePromoBanner extends StatefulWidget {
  final String language; final VoidCallback onTap;
  const MarketplacePromoBanner({super.key, required this.language, required this.onTap});
  @override State<MarketplacePromoBanner> createState() => _MarketplacePromoBannerState();
}
class _MarketplacePromoBannerState extends State<MarketplacePromoBanner> {
  int _index = 0; late final Timer _timer;
  static const _messages = <String, List<List<String>>>{
    'en': [
      ['SELL MORE WITH SOKOLINK', 'Reach more local customers. Put your products in front of Tanzania.', 'Explore seller tools'],
      ['MAKE YOUR LISTING STAND OUT', 'Promote your products and help shoppers discover your shop.', 'Discover Super Seller'],
      ['YOUR FIRST 5 LISTINGS ARE FREE', 'Start selling today. Add your products and grow your business.', 'Start selling'],
    ],
    'sw': [
      ['UZA ZAIDI NA SOKOLINK', 'Fikia wateja wengi zaidi nchini Tanzania.', 'Tazama huduma za wauzaji'],
      ['ANGAZISHA TANGAZO LAKO', 'Tangaza bidhaa zako ili wanunuzi wazione kwa urahisi.', 'Jua kuhusu Super Seller'],
      ['MATANGAZO 5 YA KWANZA NI BURE', 'Anza kuuza leo na kukuza biashara yako.', 'Anza kuuza'],
    ],
    'ar': [
      ['بِع أكثر مع SokoLink', 'اعرض منتجاتك أمام عدد أكبر من العملاء في تنزانيا.', 'اكتشف أدوات البائع'],
      ['اجعل إعلانك أكثر ظهوراً', 'روّج لمنتجاتك وساعد المشترين في العثور على متجرك.', 'اكتشف Super Seller'],
      ['أول 5 إعلانات مجانية', 'ابدأ البيع اليوم وأضف منتجاتك ونمّ تجارتك.', 'ابدأ البيع'],
    ],
    'fr': [
      ['VENDEZ PLUS AVEC SOKOLINK', 'Touchez davantage de clients en Tanzanie.', 'Découvrir les outils vendeur'],
      ['METTEZ VOTRE ANNONCE EN AVANT', 'Faites découvrir vos produits et votre boutique.', 'Découvrir Super Seller'],
      ['VOS 5 PREMIÈRES ANNONCES SONT GRATUITES', 'Commencez à vendre et développez votre activité.', 'Commencer à vendre'],
    ],
  };
  @override void initState() { super.initState(); _timer = Timer.periodic(const Duration(seconds: 5), (_) { if (mounted) setState(() => _index = (_index + 1) % 3); }); }
  @override void dispose() { _timer.cancel(); super.dispose(); }
  @override Widget build(BuildContext context) {
    final messages = _messages[widget.language] ?? _messages['en']!;
    final item = messages[_index];
    return Padding(padding: const EdgeInsets.fromLTRB(20, 4, 20, 14), child: Material(color: Colors.transparent,
      child: InkWell(onTap: widget.onTap, borderRadius: BorderRadius.circular(22),
        child: AnimatedContainer(duration: const Duration(milliseconds: 650), padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            gradient: LinearGradient(begin: Alignment(-1 + .35 * math.sin(_index * 2.1), -1), end: Alignment(1, 1),
              colors: const [Color(0xFF102C59), _marketBlue, _marketSky]),
            borderRadius: BorderRadius.circular(22), border: Border.all(color: _marketGold.withOpacity(.72), width: 1.1),
            boxShadow: [BoxShadow(color: _marketInk.withOpacity(.12), blurRadius: 14, offset: const Offset(0, 6))]),
          child: Row(children: [
            Expanded(child: AnimatedSwitcher(duration: const Duration(milliseconds: 450),
              transitionBuilder: (child, animation) => FadeTransition(opacity: animation,
                child: SlideTransition(position: Tween<Offset>(begin: const Offset(0, .12), end: Offset.zero).animate(animation), child: child)),
              child: Column(key: ValueKey('$_index-${widget.language}'), crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(item[0], style: const TextStyle(color: Color(0xFFFFE5A3), fontSize: 10, fontWeight: FontWeight.w900, letterSpacing: .6)),
                const SizedBox(height: 8),
                Text(item[1], style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w800, height: 1.25)),
                const SizedBox(height: 12),
                Row(mainAxisSize: MainAxisSize.min, children: [Text(item[2], style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w800)),
                  const SizedBox(width: 5), const Icon(Icons.arrow_forward_rounded, color: Colors.white, size: 15)]),
              ]))),
            const SizedBox(width: 8), const Icon(Icons.workspace_premium_rounded, color: Color(0xFFFFE5A3), size: 48),
          ]),
        ),
      ),
    ));
  }
}
