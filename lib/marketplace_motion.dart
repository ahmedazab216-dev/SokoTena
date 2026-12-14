import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

const _blue = Color(0xFF1769E0);
const _sky = Color(0xFF0EA5E9);
const _ink = Color(0xFF102544);
const _gold = Color(0xFFF2C66D);

class AnimatedMarketBackdrop extends StatefulWidget {
  final int style;
  const AnimatedMarketBackdrop({super.key, this.style = 0});
  @override State<AnimatedMarketBackdrop> createState() => _AnimatedMarketBackdropState();
}
class _AnimatedMarketBackdropState extends State<AnimatedMarketBackdrop> with SingleTickerProviderStateMixin {
  late final AnimationController c;
  @override void initState() { super.initState(); c = AnimationController(vsync: this, duration: const Duration(seconds: 18))..repeat(); }
  @override void dispose() { c.dispose(); super.dispose(); }
  @override Widget build(BuildContext context) => IgnorePointer(child: AnimatedBuilder(
    animation: c,
    builder: (_, __) {
      final t = c.value * math.pi * 2;
      final colors = widget.style == 1
          ? const [Color(0xFF101827), Color(0xFF1C2B40), Color(0xFF111827)]
          : widget.style == 2
              ? const [Color(0xFFE9F7EC), Color(0xFFE8F2FF), Color(0xFFFFF4D5)]
              : const [Color(0xFFFFE58A), Color(0xFFFFF5C9), Color(0xFFFFE7A3)];
      final red = widget.style == 1 ? const Color(0xFFFF6B63) : const Color(0xFFD92D20);
      return Stack(fit: StackFit.expand, children: [
        DecoratedBox(decoration: BoxDecoration(
          gradient: LinearGradient(begin: Alignment(-1 + .18 * math.sin(t), -1), end: Alignment.bottomRight, colors: colors))),
        Positioned(
          left: -70 + math.sin(t) * 18, top: -95 + math.cos(t) * 12,
          child: Container(width: 250, height: 250, decoration: BoxDecoration(
            shape: BoxShape.circle, color: (widget.style == 1 ? const Color(0xFF38577C) : const Color(0xFFFFC928)).withOpacity(.16))),
        ),
        Positioned(
          right: -90 + math.cos(t) * 22, bottom: -110 + math.sin(t) * 18,
          child: Container(width: 300, height: 300, decoration: BoxDecoration(
            shape: BoxShape.circle, color: (widget.style == 1 ? const Color(0xFF4B6585) : const Color(0xFF1769E0)).withOpacity(.08))),
        ),
        // Animated red brand ribbons in light mode; flag-inspired green/blue ribbons in flag mode.
        if (widget.style != 1)
          Positioned(right: -34 + 10 * math.sin(t), top: 110,
            child: Transform.rotate(angle: -.42, child: Container(width: 190, height: 7,
              decoration: BoxDecoration(color: widget.style == 2 ? const Color(0xFF16834A).withOpacity(.30) : red.withOpacity(.28), borderRadius: BorderRadius.circular(8))))),
        if (widget.style == 0)
          Positioned(left: -30, bottom: 145,
            child: Transform.rotate(angle: -.42, child: Container(width: 170, height: 5,
              decoration: BoxDecoration(color: red.withOpacity(.24), borderRadius: BorderRadius.circular(8))))),
        if (widget.style == 2)
          Positioned(left: -40, top: 250,
            child: Transform.rotate(angle: -.52, child: Container(width: 230, height: 12,
              decoration: BoxDecoration(color: const Color(0xFF1769E0).withOpacity(.20), borderRadius: BorderRadius.circular(8))))),
        Positioned(
          right: 22, top: 90 + math.sin(t * .65) * 10,
          child: Container(width: 54, height: 54, decoration: BoxDecoration(
            shape: BoxShape.circle, color: Colors.white.withOpacity(widget.style == 1 ? .045 : .23))),
        ),
      ]);
    },
  ));
}

class MarketplacePromoBanner extends StatefulWidget {
  final String language; final ValueChanged<int> onTap;
  const MarketplacePromoBanner({super.key,required this.language,required this.onTap});
  @override State<MarketplacePromoBanner> createState()=>_MarketplacePromoBannerState();
}
class _MarketplacePromoBannerState extends State<MarketplacePromoBanner> with SingleTickerProviderStateMixin {
  int index=0; late final Timer timer; late final AnimationController _bannerMotion;
  static const messages=<String,List<List<String>>>{
    'en':[
      ['WELCOME TO SOKOLINK','Buy and sell locally in Tanzania. Join free and discover great deals.','Create your account'],
      ['SELLER PACKAGES','Unlock Super Seller visibility, featured listings and more customer reach.','View seller plans'],
      ['SUPER SELLER BOOST','Feature your best ads so more shoppers notice your products.','Promote your products'],
      ['YOUR FIRST 5 LISTINGS ARE FREE','Start selling today. No listing fee for your first five ads.','Start selling']],
    'sw':[
      ['KARIBU SOKOLINK','Nunua na uza karibu nawe Tanzania. Jiunge bure na ugundue ofa.','Fungua akaunti'],
      ['VIFURUSHI VYA WAUZAJI','Pata mwonekano zaidi kwa Super Seller na matangazo yaliyoangaziwa.','Tazama vifurushi'],
      ['ANGAZISHA TANGAZO LAKO','Angazia bidhaa zako ili wanunuzi wengi zaidi wazione.','Tangaza bidhaa'],
      ['MATANGAZO 5 YA KWANZA BURE','Anza kuuza leo bila ada ya matangazo yako matano ya kwanza.','Anza kuuza']],
    'ar':[
      ['مرحباً بك في SokoLink','اشترِ وبِع بالقرب منك في تنزانيا. سجّل مجاناً واكتشف العروض.','أنشئ حسابك'],
      ['باقات البائعين','احصل على ظهور أكبر مع Super Seller والإعلانات المميزة.','شاهد باقات البائعين'],
      ['روّج لمنتجاتك','اجعل أفضل إعلاناتك مميزة ليشاهدها عدد أكبر من المشترين.','روّج الآن'],
      ['أول 5 إعلانات مجانية','ابدأ البيع اليوم دون رسوم على أول خمسة إعلانات.','ابدأ البيع']],
    'fr':[
      ['BIENVENUE SUR SOKOLINK','Achetez et vendez près de chez vous en Tanzanie. Inscription gratuite.','Créer un compte'],
      ['OFFRES POUR VENDEURS','Gagnez en visibilité avec Super Seller et les annonces à la une.','Voir les forfaits'],
      ['BOOSTEZ VOS ANNONCES','Mettez vos meilleurs produits en avant auprès des acheteurs.','Promouvoir mes produits'],
      ['5 PREMIÈRES ANNONCES GRATUITES','Commencez à vendre sans frais pour vos cinq premières annonces.','Commencer à vendre']]
  };
  @override void initState(){super.initState();_bannerMotion=AnimationController(vsync:this,duration:const Duration(milliseconds:1900))..repeat();timer=Timer.periodic(const Duration(milliseconds:3400),(_){if(mounted)setState(()=>index=(index+1)%4);});}
  @override void dispose(){timer.cancel();_bannerMotion.dispose();super.dispose();}
  @override
  Widget build(BuildContext context) {
    final item = (messages[widget.language] ?? messages['en']!)[index];
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => widget.onTap(index),
          borderRadius: BorderRadius.circular(22),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 550),
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment(-1 + .35 * math.sin(index * 2.1), -1),
                end: Alignment.bottomRight,
                colors: const [Color(0xFF102C59), _blue, _sky],
              ),
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: _gold.withOpacity(.9), width: 1.4),
              boxShadow: [BoxShadow(color: _ink.withOpacity(.22), blurRadius: 18, offset: const Offset(0, 7))],
            ),
            child: Row(
              children: [
                Expanded(
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 420),
                    transitionBuilder: (child, animation) => FadeTransition(
                      opacity: animation,
                      child: SlideTransition(
                        position: Tween<Offset>(begin: const Offset(0, .14), end: Offset.zero).animate(animation),
                        child: child,
                      ),
                    ),
                    child: Column(
                      key: ValueKey(index.toString() + widget.language),
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(item[0], style: const TextStyle(color: Color(0xFFFFE5A3), fontSize: 11, fontWeight: FontWeight.w900, letterSpacing: .7)),
                        const SizedBox(height: 8),
                        Text(item[1], style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w800, height: 1.25)),
                        const SizedBox(height: 13),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(item[2], style: const TextStyle(color: _ink, fontSize: 11, fontWeight: FontWeight.w900)),
                              const SizedBox(width: 6),
                              const Icon(Icons.arrow_forward_rounded, color: _ink, size: 15),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                const Icon(Icons.storefront_rounded, color: Color(0xFFFFE5A3), size: 48),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class MarketplaceMediaItem {
  final String name,price; final List<String> imagePaths,imageUrls; final String? videoUrl;
  const MarketplaceMediaItem({required this.name,required this.price,this.imagePaths=const [],this.imageUrls=const [],this.videoUrl});
}
class MarketplaceMediaShowcase extends StatefulWidget {
  final List<MarketplaceMediaItem> items; final VoidCallback onTap;
  const MarketplaceMediaShowcase({super.key,required this.items,required this.onTap});
  @override State<MarketplaceMediaShowcase> createState()=>_MarketplaceMediaShowcaseState();
}
class _MarketplaceMediaShowcaseState extends State<MarketplaceMediaShowcase> with SingleTickerProviderStateMixin {
  int itemIndex=0,photoIndex=0; Timer? itemTimer,photoTimer; VideoPlayerController? video; late final AnimationController singlePhotoMotion;
  @override void initState(){
    super.initState();
    singlePhotoMotion=AnimationController(vsync:this,duration:const Duration(milliseconds:3600))..repeat(reverse:true);
    itemTimer=Timer.periodic(const Duration(milliseconds:4600),(_){if(!mounted||widget.items.length<2)return;setState((){itemIndex=(itemIndex+1)%widget.items.length;photoIndex=0;});prepareVideo();});
    photoTimer=Timer.periodic(const Duration(milliseconds:1750),(_){if(!mounted)return;if(photos.length>1&&(video==null||!video!.value.isInitialized))setState(()=>photoIndex=(photoIndex+1)%photos.length);});
    prepareVideo();
  }
  List<String> get photos {if(widget.items.isEmpty)return const [];final p=widget.items[itemIndex];return [...p.imagePaths,...p.imageUrls];}
  Future<void> prepareVideo() async {
    final url=widget.items.isEmpty?null:widget.items[itemIndex].videoUrl;
    final old=video;video=null;await old?.dispose();
    if(url==null||url.isEmpty||!mounted){if(mounted)setState((){});return;}
    final c=VideoPlayerController.networkUrl(Uri.parse(url));video=c;
    try{await c.initialize();await c.setLooping(true);await c.setVolume(0);if(mounted&&identical(video,c)){await c.play();setState((){});}else{await c.dispose();}}
    catch(_){if(identical(video,c))video=null;await c.dispose();if(mounted)setState((){});}
  }
  @override void didUpdateWidget(covariant MarketplaceMediaShowcase oldWidget){super.didUpdateWidget(oldWidget);if(widget.items.length!=oldWidget.items.length){itemIndex=0;photoIndex=0;prepareVideo();}}
  @override void dispose(){itemTimer?.cancel();photoTimer?.cancel();video?.dispose();singlePhotoMotion.dispose();super.dispose();}
  Widget media(){
    if(video!=null&&video!.value.isInitialized&&video!.value.isPlaying)return FittedBox(fit:BoxFit.cover,child:SizedBox(width:video!.value.size.width,height:video!.value.size.height,child:VideoPlayer(video!)));
    if(photos.isEmpty)return const Center(child:Icon(Icons.storefront_rounded,color:Colors.white70,size:66));
    final path=photos[photoIndex.clamp(0,photos.length-1).toInt()];
    final image = File(path).existsSync()
      ? Image.file(File(path),fit:BoxFit.cover,width:double.infinity)
      : Image.network(path,fit:BoxFit.cover,width:double.infinity,errorBuilder:(_,__,___)=>const Center(child:Icon(Icons.image_not_supported_outlined,color:Colors.white70,size:52)));
    if (photos.length == 1) {
      return AnimatedBuilder(animation: singlePhotoMotion, builder: (_, child) {
        final t = singlePhotoMotion.value;
        return ClipRect(child: Transform.translate(
          offset: Offset(math.sin(t*math.pi*2)*5, math.cos(t*math.pi*2)*3),
          child: Transform.scale(scale: 1.02 + .055*t, child: child),
        ));
      }, child: image);
    }
    return image;
  }
  @override Widget build(BuildContext context){
    if(widget.items.isEmpty)return const SizedBox.shrink();
    final item=widget.items[itemIndex];
    return Padding(padding:const EdgeInsets.fromLTRB(16,4,16,14),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Row(children:[const Icon(Icons.play_circle_fill_rounded,color:_blue,size:21),const SizedBox(width:7),const Text('Live product showcase',style:TextStyle(color:_ink,fontSize:15,fontWeight:FontWeight.w900)),const Spacer(),const Text('Auto preview',style:TextStyle(color:Colors.black54,fontSize:10))]),
      const SizedBox(height:9),
      GestureDetector(onTap:widget.onTap,child:ClipRRect(borderRadius:BorderRadius.circular(20),child:SizedBox(height:206,width:double.infinity,child:Stack(fit:StackFit.expand,children:[
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 900),
          switchInCurve: Curves.easeOutCubic,
          switchOutCurve: Curves.easeInCubic,
          transitionBuilder: (child, animation) => FadeTransition(
            opacity: animation,
            child: SlideTransition(
              position: Tween<Offset>(begin: const Offset(.16, 0), end: Offset.zero).animate(animation),
              child: ScaleTransition(
                scale: Tween<double>(begin: .92, end: 1).animate(animation),
                child: child,
              ),
            ),
          ),
          child: KeyedSubtree(
            key: ValueKey(item.name+photoIndex.toString()+(video?.value.isInitialized.toString()??'false')),
            child: media(),
          ),
        ),
        DecoratedBox(decoration:BoxDecoration(gradient:LinearGradient(begin:Alignment.topCenter,end:Alignment.bottomCenter,colors:[Colors.black.withOpacity(.03),Colors.transparent,Colors.black.withOpacity(.72)]))),
        Positioned(left:14,right:14,bottom:13,child:Row(children:[Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          Text(item.name,maxLines:1,overflow:TextOverflow.ellipsis,style:const TextStyle(color:Colors.white,fontSize:17,fontWeight:FontWeight.w900)),
          const SizedBox(height:3),Text(item.price,style:const TextStyle(color:Color(0xFFFFE5A3),fontSize:14,fontWeight:FontWeight.w900))
        ])),Container(padding:const EdgeInsets.symmetric(horizontal:11,vertical:8),decoration:BoxDecoration(color:_blue,borderRadius:BorderRadius.circular(18)),
          child:const Row(children:[Text('View item',style:TextStyle(color:Colors.white,fontSize:11,fontWeight:FontWeight.w900)),SizedBox(width:4),Icon(Icons.arrow_forward,color:Colors.white,size:14)]))])),
        if(item.videoUrl!=null&&item.videoUrl!.isNotEmpty)const Positioned(right:12,top:12,child:_VideoBadge()),
        Positioned(left:12,top:12,child:Container(padding:const EdgeInsets.symmetric(horizontal:9,vertical:6),decoration:BoxDecoration(color:Colors.black.withOpacity(.55),borderRadius:BorderRadius.circular(16)),
          child:Text((itemIndex+1).toString()+' / '+widget.items.length.toString(),style:const TextStyle(color:Colors.white,fontSize:10,fontWeight:FontWeight.w800))))
      ])))),
    ]));
  }
}
class _VideoBadge extends StatelessWidget{
  const _VideoBadge();
  @override Widget build(BuildContext context)=>Container(padding:const EdgeInsets.symmetric(horizontal:9,vertical:6),decoration:BoxDecoration(color:_blue,borderRadius:BorderRadius.circular(16)),
    child:const Row(mainAxisSize:MainAxisSize.min,children:[Icon(Icons.volume_off_rounded,color:Colors.white,size:13),SizedBox(width:4),Text('VIDEO PREVIEW',style:TextStyle(color:Colors.white,fontSize:9,fontWeight:FontWeight.w900))]));
}


class AnimatedWelcomeMarketplaceHero extends StatefulWidget {
  final VoidCallback onTap;
  const AnimatedWelcomeMarketplaceHero({super.key, required this.onTap});
  @override State<AnimatedWelcomeMarketplaceHero> createState() => _AnimatedWelcomeMarketplaceHeroState();
}
class _AnimatedWelcomeMarketplaceHeroState extends State<AnimatedWelcomeMarketplaceHero> with SingleTickerProviderStateMixin {
  late final AnimationController motion;
  late final Timer productTimer;
  int index = 0;
  static const products = <List<String>>[
    ['Smartphone • Great condition', 'TZS 280,000', 'https://images.unsplash.com/photo-1511707171634-5f897ff02aa9?w=1000&auto=format&fit=crop'],
    ['Modern sofa • Special deal', 'TZS 450,000', 'https://images.unsplash.com/photo-1555041469-a586c61ea9bc?w=1000&auto=format&fit=crop'],
    ['Smart TV • Weekend offer', 'TZS 620,000', 'https://images.unsplash.com/photo-1593359677879-a4bb92f829d1?w=1000&auto=format&fit=crop'],
    ['Travel backpack • Hot pick', 'TZS 45,000', 'https://images.unsplash.com/photo-1553062407-98eeb64c6a62?w=1000&auto=format&fit=crop'],
    ['Coffee machine • Great value', 'TZS 95,000', 'https://images.unsplash.com/photo-1570222094114-d054a817e56b?w=1000&auto=format&fit=crop'],
    ['Classic watch • Limited deal', 'TZS 75,000', 'https://images.unsplash.com/photo-1523275335684-37898b6baf30?w=1000&auto=format&fit=crop'],
  ];
  @override void initState() {
    super.initState();
    motion = AnimationController(vsync: this, duration: const Duration(milliseconds: 5200))..repeat();
    productTimer = Timer.periodic(const Duration(milliseconds: 3900), (_) {
      if (mounted) setState(() => index = (index + 1) % products.length);
    });
  }
  @override void dispose() { productTimer.cancel(); motion.dispose(); super.dispose(); }
  @override Widget build(BuildContext context) {
    final item = products[index];
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 5, 16, 16),
      child: Material(color: Colors.transparent, child: InkWell(
        onTap: widget.onTap, borderRadius: BorderRadius.circular(26),
        child: Container(
          height: 252,
          decoration: BoxDecoration(
            color: const Color(0xFF0D3655),
            borderRadius: BorderRadius.circular(26),
            border: Border.all(color: const Color(0xFFD92D20), width: 2),
            boxShadow: [BoxShadow(color: _ink.withOpacity(.18), blurRadius: 20, offset: const Offset(0, 9))],
          ),
          clipBehavior: Clip.antiAlias,
          child: Stack(fit: StackFit.expand, children: [
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 1050),
              switchInCurve: Curves.easeOutQuart,
              switchOutCurve: Curves.easeInCubic,
              transitionBuilder: (child, animation) => FadeTransition(
                opacity: animation,
                child: SlideTransition(
                  position: Tween<Offset>(begin: const Offset(.18, 0), end: Offset.zero).animate(animation),
                  child: ScaleTransition(
                    scale: Tween<double>(begin: .90, end: 1.04).animate(animation),
                    child: child,
                  ),
                ),
              ),
              child: Image.network(
                item[2], key: ValueKey(item[2]), width: double.infinity, height: double.infinity, fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => const ColoredBox(color: Color(0xFFEAF0F5), child: Center(child: Icon(Icons.storefront_rounded, size: 70, color: _blue))),
              ),
            ),
            DecoratedBox(decoration: BoxDecoration(
              gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter,
                colors: [Colors.black.withOpacity(.12), Colors.transparent, Colors.black.withOpacity(.82)]))),
            Positioned(left: 16, top: 15, child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
              decoration: BoxDecoration(color: const Color(0xFFD92D20), borderRadius: BorderRadius.circular(20)),
              child: const Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.auto_awesome, color: Colors.white, size: 13), SizedBox(width: 5),
                Text('SOKOTENA PICKS', style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w900, letterSpacing: .8)),
              ]),
            )),
            Positioned(left: 16, right: 16, bottom: 16, child: Row(
              crossAxisAlignment: CrossAxisAlignment.end, children: [
                Expanded(child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 500),
                  transitionBuilder: (child, animation) => FadeTransition(opacity: animation,
                    child: SlideTransition(position: Tween<Offset>(begin: const Offset(0, .22), end: Offset.zero).animate(animation), child: child)),
                  child: Column(key: ValueKey(item[0]), crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(item[0], maxLines: 2, overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Colors.white, fontSize: 19, height: 1.12, fontWeight: FontWeight.w900)),
                    const SizedBox(height: 5),
                    Text(item[1], style: const TextStyle(color: Color(0xFFFFE58A), fontSize: 16, fontWeight: FontWeight.w900)),
                    const SizedBox(height: 5),
                    const Text('Discover your next great deal in Tanzania', style: TextStyle(color: Colors.white70, fontSize: 10.5)),
                  ]),
                )),
                const SizedBox(width: 8),
                Container(padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
                  decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(22)),
                  child: const Row(mainAxisSize: MainAxisSize.min, children: [
                    Text('Explore', style: TextStyle(color: _ink, fontSize: 11, fontWeight: FontWeight.w900)),
                    SizedBox(width: 5), Icon(Icons.arrow_forward_rounded, color: _ink, size: 15),
                  ]),
                ),
              ],
            )),
            Positioned(right: 15, top: 16, child: Text('${index + 1} / ${products.length}',
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 11))),
            Positioned(right: 14, bottom: 83, child: AnimatedBuilder(animation: motion, builder: (_, __) {
              final pulse = .96 + .04 * math.sin(motion.value * math.pi * 2);
              return Transform.scale(scale: pulse, child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(color: const Color(0xFFD92D20).withOpacity(.94), borderRadius: BorderRadius.circular(18)),
                child: const Text('SPECIAL OFFER', style: TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.w900, letterSpacing: .5)),
              ));
            })),
          ]),
        ),
      )),
    );
  }
}
