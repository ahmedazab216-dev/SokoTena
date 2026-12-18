import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:video_player/video_player.dart';

const _marketGreen = Color(0xFF1EB53A);
const _flagYellow = Color(0xFFFFFF00);
const _ink = Color(0xFF102544);
const _gold = Color(0xFFF2C66D);

class MarketplacePromoBanner extends StatefulWidget {
  final String language;
  final ValueChanged<int> onTap;
  const MarketplacePromoBanner({super.key, required this.language, required this.onTap});
  @override State<MarketplacePromoBanner> createState() => _MarketplacePromoBannerState();
}

class _MarketplacePromoBannerState extends State<MarketplacePromoBanner> with SingleTickerProviderStateMixin {
  late final AnimationController _motion;
  static const messages = <String, List<String>>{
    'en': ['WELCOME TO SOKOLINK', 'Buy and sell locally in Tanzania. Join free and discover great deals.', 'Create your account'],
    'sw': ['KARIBU SOKOLINK', 'Nunua na uza karibu nawe Tanzania. Jiunge bure na ugundue ofa.', 'Fungua akaunti'],
    'ar': ['مرحباً بك في SokoLink', 'اشترِ وبِع بالقرب منك في تنزانيا. سجّل مجاناً واكتشف العروض.', 'أنشئ حسابك'],
    'fr': ['BIENVENUE SUR SOKOLINK', 'Achetez et vendez près de chez vous en Tanzanie. Inscription gratuite.', 'Créer un compte'],
  };
  static const offerLabels = <String, List<String>>{
    'en': ['5 listings FREE', 'Featured ads', 'Seller plans'],
    'sw': ['Matangazo 5 BURE', 'Matangazo maalum', 'Mipango ya wauzaji'],
    'ar': ['أول 5 إعلانات مجاناً', 'إعلانات مميزة', 'باقات البائعين'],
    'fr': ['5 annonces GRATUITES', 'Annonces vedettes', 'Offres vendeurs'],
  };

  @override void initState() {
    super.initState();
    _motion = AnimationController(vsync: this, duration: const Duration(seconds: 6))..repeat();
  }

  @override void dispose() { _motion.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    final item = messages[widget.language] ?? messages['en']!;
    final offers = offerLabels[widget.language] ?? offerLabels['en']!;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => widget.onTap(0),
          borderRadius: BorderRadius.circular(22),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(22),
            child: AnimatedBuilder(
              animation: _motion,
              builder: (context, _) {
                final t = _motion.value;
                return Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment(-1 + 2*t, -1),
                      end: Alignment(1 - 2*t, 1),
                      colors: const [Color(0xFF073B18), Color(0xFF0B5D1E), _marketGreen, Color(0xFF087C38), _flagYellow],
                      stops: const [0, .28, .55, .78, 1],
                    ),
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: _gold.withOpacity(.95), width: 1.4),
                    boxShadow: [BoxShadow(color: _ink.withOpacity(.22), blurRadius: 16, offset: const Offset(0, 6))],
                  ),
                  child: Stack(children: [
                    Positioned(right: -22 + math.sin(t*math.pi*2)*12, top: -34 + math.cos(t*math.pi*2)*8,
                      child: Container(width: 142, height: 142, decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white.withOpacity(.10)))),
                    Positioned(right: 42 + math.cos(t*math.pi*2)*13, bottom: -58,
                      child: Container(width: 112, height: 112, decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: Colors.white.withOpacity(.17), width: 2)))),
                    Row(children: [
                      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(item[0], style: const TextStyle(color: Color(0xFFFFE5A3), fontSize: 11, fontWeight: FontWeight.w900, letterSpacing: .7)),
                        const SizedBox(height: 8),
                        Text(item[1], style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w800, height: 1.25)),
                        const SizedBox(height: 13),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)),
                          child: Text(item[2], style: const TextStyle(color: _ink, fontSize: 11, fontWeight: FontWeight.w900)),
                        ),
                        const SizedBox(height: 10),
                        Wrap(spacing: 6, runSpacing: 6, children: [
                          for (var i = 0; i < offers.length; i++)
                            InkWell(
                              borderRadius: BorderRadius.circular(16),
                              onTap: () => widget.onTap(const [3, 1, 2][i]),
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
                                decoration: BoxDecoration(color: Colors.white.withOpacity(.96), borderRadius: BorderRadius.circular(16), border: Border.all(color: _gold)),
                                child: Text(offers[i], style: const TextStyle(color: _ink, fontSize: 9, fontWeight: FontWeight.w900)),
                              ),
                            ),
                        ]),
                      ])),
                      const SizedBox(width: 8),
                      Transform.translate(
                        offset: Offset(0, math.sin(t*math.pi*2)*7),
                        child: const Icon(Icons.storefront_rounded, color: Color(0xFFFFE5A3), size: 52),
                      ),
                    ]),
                  ]),
                );
              },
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
  int itemIndex=0,photoIndex=0; Timer? itemTimer,photoTimer; VideoPlayerController? video;
  @override void initState(){
    super.initState();
    itemTimer=Timer.periodic(const Duration(milliseconds:3000),(_){if(!mounted||widget.items.length<2)return;setState((){itemIndex=(itemIndex+1)%widget.items.length;photoIndex=0;});prepareVideo();});
    photoTimer=Timer.periodic(const Duration(milliseconds:1150),(_){if(!mounted)return;if(photos.length>1&&(video==null||!video!.value.isInitialized))setState(()=>photoIndex=(photoIndex+1)%photos.length);});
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
  @override void dispose(){itemTimer?.cancel();photoTimer?.cancel();video?.dispose();super.dispose();}
  Widget media(){
    if(video!=null&&video!.value.isInitialized&&video!.value.isPlaying)return FittedBox(fit:BoxFit.cover,child:SizedBox(width:video!.value.size.width,height:video!.value.size.height,child:VideoPlayer(video!)));
    if(photos.isEmpty)return const Center(child:Icon(Icons.storefront_rounded,color:Colors.white70,size:66));
    final path=photos[photoIndex.clamp(0,photos.length-1).toInt()];
    final image = File(path).existsSync()
      ? Image.file(File(path),fit:BoxFit.cover,width:double.infinity)
      : Image.network(path,fit:BoxFit.cover,width:double.infinity,errorBuilder:(_,__,___)=>const Center(child:Icon(Icons.image_not_supported_outlined,color:Colors.white70,size:52)));
    return image;
  }
  @override Widget build(BuildContext context){
    if(widget.items.isEmpty)return const SizedBox.shrink();
    final item=widget.items[itemIndex];
    return Padding(padding:const EdgeInsets.fromLTRB(16,4,16,14),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Row(children:[const Icon(Icons.play_circle_fill_rounded,color:_marketGreen,size:21),const SizedBox(width:7),const Text('Live product showcase',style:TextStyle(color:_ink,fontSize:15,fontWeight:FontWeight.w900)),const Spacer(),const Text('Auto preview',style:TextStyle(color:Colors.black54,fontSize:10))]),
      const SizedBox(height:9),
      GestureDetector(onTap:widget.onTap,child:ClipRRect(borderRadius:BorderRadius.circular(20),child:SizedBox(height:206,width:double.infinity,child:Stack(fit:StackFit.expand,children:[
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 760),
          switchInCurve: Curves.easeInOutCubic,
          switchOutCurve: Curves.easeInOutCubic,
          transitionBuilder: (child, animation) => FadeTransition(
            opacity: animation,
            child: SlideTransition(
              position: Tween<Offset>(begin: const Offset(.06, 0), end: Offset.zero)
                .animate(CurvedAnimation(parent: animation, curve: Curves.easeInOutCubic)),
              child: child,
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
        ])),Container(padding:const EdgeInsets.symmetric(horizontal:11,vertical:8),decoration:BoxDecoration(color:_marketGreen,borderRadius:BorderRadius.circular(18)),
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
  @override Widget build(BuildContext context)=>Container(padding:const EdgeInsets.symmetric(horizontal:9,vertical:6),decoration:BoxDecoration(color:_marketGreen,borderRadius:BorderRadius.circular(16)),
    child:const Row(mainAxisSize:MainAxisSize.min,children:[Icon(Icons.volume_off_rounded,color:Colors.white,size:13),SizedBox(width:4),Text('VIDEO PREVIEW',style:TextStyle(color:Colors.white,fontSize:9,fontWeight:FontWeight.w900))]));
}


class WelcomeMarketplaceHero extends StatelessWidget {
  final VoidCallback onTap;
  const WelcomeMarketplaceHero({super.key, required this.onTap});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 5, 16, 14),
    child: Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(22),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(22),
          child: SizedBox(
            height: 220,
            width: double.infinity,
            child: Stack(fit: StackFit.expand, children: [
              Image.network(
                'https://images.unsplash.com/photo-1553062407-98eeb64c6a62?w=1200&auto=format&fit=crop',
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => const ColoredBox(
                  color: Color(0xFFE8D9AE),
                  child: Center(child: Icon(Icons.storefront_rounded, size: 58, color: _ink)),
                ),
              ),
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0x11000000), Color(0x00000000), Color(0xE6000000)],
                  ),
                ),
              ),
              const Positioned(
                left: 16, top: 14,
                child: Text('SOKOLINK • TANZANIA', style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w900, letterSpacing: .8)),
              ),
              const Positioned(
                left: 17, right: 16, bottom: 16,
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  Text('Buy and sell locally', style: TextStyle(color: Colors.white, fontSize: 23, fontWeight: FontWeight.w900, shadows: [Shadow(color: Colors.black54, blurRadius: 8)])),
                  SizedBox(height: 4),
                  Text('Discover great deals from sellers across Tanzania.', maxLines: 2, style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600, shadows: [Shadow(color: Colors.black54, blurRadius: 6)])),
                  SizedBox(height: 10),
                  Text('Explore the marketplace  →', style: TextStyle(color: Color(0xFFFFE5A3), fontSize: 12, fontWeight: FontWeight.w900)),
                ]),
              ),
            ]),
          ),
        ),
      ),
    ),
  );
}


class AnimatedWelcomeMarketplaceHero extends StatefulWidget {
  final VoidCallback onTap;
  const AnimatedWelcomeMarketplaceHero({super.key, required this.onTap});
  @override State<AnimatedWelcomeMarketplaceHero> createState() => _AnimatedWelcomeMarketplaceHeroState();
}
class _AnimatedWelcomeMarketplaceHeroState extends State<AnimatedWelcomeMarketplaceHero> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  int _index = 0;
  static const _slides = <Map<String,String>>[
    {'image':'https://images.unsplash.com/photo-1511707171634-5f897ff02aa9?w=1200&auto=format&fit=crop','title':'Buy and sell locally','subtitle':'Phones, tablets and electronics across Tanzania.'},
    {'image':'https://images.unsplash.com/photo-1555041469-a586c61ea9bc?w=1200&auto=format&fit=crop','title':'Discover home & furniture','subtitle':'Find sofas, TVs, appliances and useful home deals.'},
    {'image':'https://images.unsplash.com/photo-1542291026-7eec264c27ff?w=1200&auto=format&fit=crop','title':'Fashion, shoes & accessories','subtitle':'Explore great finds from sellers near you.'},
    {'image':'https://images.unsplash.com/photo-1492144534655-ae79c964c9d7?w=1200&auto=format&fit=crop','title':'More choices. One marketplace.','subtitle':'Join SokoLink and reach customers around Tanzania.'},
  ];
  @override void initState() {
    super.initState();
    _controller = AnimationController(vsync:this,duration:const Duration(milliseconds:1050))..repeat();
    Future<void>.delayed(const Duration(milliseconds:1150),() {
      if(!mounted)return;
      setState(()=>_index=(_index+1)%_slides.length);
      _scheduleNext();
    });
  }
  void _scheduleNext() {
    Future<void>.delayed(const Duration(milliseconds:2100),() {
      if(!mounted)return;
      setState(()=>_index=(_index+1)%_slides.length);
      _scheduleNext();
    });
  }
  @override void dispose(){_controller.dispose();super.dispose();}
  @override Widget build(BuildContext context) {
    final slide=_slides[_index];
    return Padding(
      padding:const EdgeInsets.fromLTRB(16,5,16,14),
      child:Material(color:Colors.transparent,child:InkWell(
        onTap:widget.onTap,borderRadius:BorderRadius.circular(22),
        child:ClipRRect(borderRadius:BorderRadius.circular(22),child:SizedBox(
          height:220,width:double.infinity,
          child:Stack(fit:StackFit.expand,children:[
            AnimatedBuilder(
              animation: _controller,
              builder: (context, child) {
                final t = _controller.value * math.pi * 2;
                return Transform.translate(
                  offset: Offset.zero,
                  child: Transform.scale(scale: 1.035, child: child),
                );
              },
              child: AnimatedSwitcher(duration:const Duration(milliseconds:720),child:Image.network(
                slide['image']!,key:ValueKey(slide['image']),fit:BoxFit.cover,
                errorBuilder:(_,__,___)=>const ColoredBox(color:Color(0xFF66752B),child:Center(child:Icon(Icons.storefront_rounded,size:64,color:Colors.white))),
              )),
            ),
            Positioned(
              right: 10, top: 32, width: 126, height: 126,
              child: IgnorePointer(child: Opacity(
                opacity: .82,
                child: Container(
                  decoration: BoxDecoration(
                    color: Colors.black.withOpacity(.16),
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: Colors.white.withOpacity(.20)),
                  ),
                  padding: const EdgeInsets.all(8),
                  child: SvgPicture.asset('assets/branding/sokolink_logo_watermark.svg', fit: BoxFit.contain),
                ),
              )),
            ),
            const DecoratedBox(decoration:BoxDecoration(gradient:LinearGradient(begin:Alignment.topCenter,end:Alignment.bottomCenter,colors:[Color(0x22000000),Color(0x00000000),Color(0xE8000000)]))),
            Positioned(left:16,top:14,child:Container(padding:const EdgeInsets.symmetric(horizontal:10,vertical:6),decoration:BoxDecoration(color:const Color(0xFFFFFF00),borderRadius:BorderRadius.circular(20)),child:const Text('SOKOLINK • TANZANIA',style:TextStyle(color:Color(0xFF26320A),fontSize:10,fontWeight:FontWeight.w900)))),
            Positioned(left:17,right:16,bottom:16,child:Column(crossAxisAlignment:CrossAxisAlignment.start,mainAxisSize:MainAxisSize.min,children:[
              Text(slide['title']!,style:const TextStyle(color:Colors.white,fontSize:23,fontWeight:FontWeight.w900,shadows:[Shadow(color:Colors.black87,blurRadius:8)])),
              const SizedBox(height:4),
              Text(slide['subtitle']!,maxLines:2,style:const TextStyle(color:Colors.white,fontSize:12,fontWeight:FontWeight.w700,shadows:[Shadow(color:Colors.black87,blurRadius:6)])),
              const SizedBox(height:10),
              const Text('Explore the marketplace  →',style:TextStyle(color:Color(0xFFFFFF00),fontSize:12,fontWeight:FontWeight.w900)),
            ])),
            Positioned(
              right: 13,
              top: 16,
              child: Row(
                children: List<Widget>.generate(_slides.length, (i) {
                  return Container(
                    width: i == _index ? 18 : 6,
                    height: 6,
                    margin: const EdgeInsets.only(left: 4),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(i == _index ? 1 : .55),
                      borderRadius: BorderRadius.circular(8),
                    ),
                  );
                }),
              ),
            ),
          ]),
        )),
      )),
    );
  }
}

class CategoryProductCarousel extends StatefulWidget {
  const CategoryProductCarousel({super.key});
  @override State<CategoryProductCarousel> createState()=>_CategoryProductCarouselState();
}
class _CategoryProductCarouselState extends State<CategoryProductCarousel> {
  int _index=0;
  static const _items=<Map<String,String>>[
    {'title':'Smartphones & tablets','image':'https://images.unsplash.com/photo-1511707171634-5f897ff02aa9?w=900&auto=format&fit=crop'},
    {'title':'Furniture & home','image':'https://images.unsplash.com/photo-1555041469-a586c61ea9bc?w=900&auto=format&fit=crop'},
    {'title':'Televisions & electronics','image':'https://images.unsplash.com/photo-1593359677879-a4bb92f829d1?w=900&auto=format&fit=crop'},
    {'title':'Shoes & fashion','image':'https://images.unsplash.com/photo-1542291026-7eec264c27ff?w=900&auto=format&fit=crop'},
    {'title':'Cars & vehicles','image':'https://images.unsplash.com/photo-1492144534655-ae79c964c9d7?w=900&auto=format&fit=crop'},
    {'title':'Bags & accessories','image':'https://images.unsplash.com/photo-1553062407-98eeb64c6a62?w=900&auto=format&fit=crop'},
  ];
  @override void initState(){super.initState();Future<void>.delayed(const Duration(milliseconds:1600),_advance);}
  void _advance(){if(!mounted)return;setState(()=>_index=(_index+1)%_items.length);Future<void>.delayed(const Duration(milliseconds:1600),_advance);}
  @override Widget build(BuildContext context){
    final item=_items[_index];
    return Padding(padding:const EdgeInsets.fromLTRB(16,0,16,14),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      const Padding(padding:EdgeInsets.only(bottom:9),child:Text('Explore products across every category',style:TextStyle(fontSize:15,fontWeight:FontWeight.w900,color:Color(0xFF26320A)))),
      ClipRRect(borderRadius:BorderRadius.circular(18),child:SizedBox(height:148,width:double.infinity,child:Stack(fit:StackFit.expand,children:[
        AnimatedSwitcher(duration:const Duration(milliseconds:720),transitionBuilder:(child,animation)=>FadeTransition(opacity:animation,child:SlideTransition(position:Tween<Offset>(begin:const Offset(.06,0),end:Offset.zero).animate(CurvedAnimation(parent:animation,curve:Curves.easeInOutCubic)),child:child)),child:Image.network(item['image']!,key:ValueKey(item['image']),fit:BoxFit.cover,errorBuilder:(_,__,___)=>const ColoredBox(color:Color(0xFF808000),child:Icon(Icons.shopping_bag,color:Colors.white,size:48)))),
        const DecoratedBox(decoration:BoxDecoration(gradient:LinearGradient(begin:Alignment.center,end:Alignment.bottomCenter,colors:[Colors.transparent,Color(0xCC000000)]))),
        Positioned(left:14,bottom:13,child:Text(item['title']!,style:const TextStyle(color:Colors.white,fontSize:17,fontWeight:FontWeight.w900))),
        Positioned(right:12,top:12,child:Container(padding:const EdgeInsets.symmetric(horizontal:9,vertical:5),decoration:BoxDecoration(color:const Color(0xFFFFFF00),borderRadius:BorderRadius.circular(15)),child:Text('${_index+1} / ${_items.length}',style:const TextStyle(color:Color(0xFF26320A),fontSize:10,fontWeight:FontWeight.w900)))),
      ]))),
    ]));
  }
}


/// Four independently animated tiles backed by actual active marketplace
/// listings. Each tile cycles through its own products and photos.
class MarketplaceLiveGridShowcase extends StatefulWidget {
  final List<MarketplaceMediaItem> items;
  final ValueChanged<int> onTap;
  const MarketplaceLiveGridShowcase({super.key, required this.items, required this.onTap});
  @override State<MarketplaceLiveGridShowcase> createState() => _MarketplaceLiveGridShowcaseState();
}

class _MarketplaceLiveGridShowcaseState extends State<MarketplaceLiveGridShowcase> {
  final List<int> _productIndexes = [0, 1, 2, 3];
  final List<int> _photoIndexes = [0, 0, 0, 0];
  final List<Timer> _timers = [];

  List<String> _photos(int tile) {
    if (widget.items.isEmpty) return const [];
    final item = widget.items[_productIndexes[tile] % widget.items.length];
    return [...item.imagePaths, ...item.imageUrls];
  }

  @override void initState() {
    super.initState();
    for (var tile = 0; tile < 4; tile++) {
      final index = tile;
      _timers.add(Timer.periodic(Duration(milliseconds: 2350 + tile * 170), (_) {
        if (!mounted) return;
        final count = _photos(index).length;
        if (count > 1) setState(() => _photoIndexes[index] = (_photoIndexes[index] + 1) % count);
      }));
      _timers.add(Timer.periodic(Duration(milliseconds: 5200 + tile * 350), (_) {
        if (!mounted || widget.items.length <= 1) return;
        setState(() {
          _productIndexes[index] = (_productIndexes[index] + 1) % widget.items.length;
          _photoIndexes[index] = 0;
        });
      }));
    }
  }

  @override void didUpdateWidget(covariant MarketplaceLiveGridShowcase oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.items.length != widget.items.length) {
      for (var i = 0; i < 4; i++) {
        _productIndexes[i] = i % (widget.items.isEmpty ? 1 : widget.items.length);
        _photoIndexes[i] = 0;
      }
    }
  }

  @override void dispose() {
    for (final timer in _timers) { timer.cancel(); }
    super.dispose();
  }

  Widget _tile(BuildContext context, int tile) {
    if (tile >= widget.items.length) {
      return DecoratedBox(
        decoration: BoxDecoration(color: Theme.of(context).colorScheme.surfaceContainerHighest, borderRadius: BorderRadius.circular(15)),
        child: const Center(child: Icon(Icons.storefront_rounded, size: 34)),
      );
    }
    final productIndex = _productIndexes[tile] % widget.items.length;
    final item = widget.items[productIndex];
    final photos = _photos(tile);
    final photoIndex = photos.isEmpty ? 0 : _photoIndexes[tile] % photos.length;
    final source = photos.isEmpty ? '' : photos[photoIndex];
    final isFile = source.isNotEmpty && !source.startsWith('http') && File(source).existsSync();
    Widget image;
    if (source.isEmpty) {
      image = const ColoredBox(color: Color(0xFF1B3927), child: Center(child: Icon(Icons.image_outlined, color: Colors.white70, size: 32)));
    } else if (isFile) {
      image = Image.file(File(source), key: ValueKey(source), fit: BoxFit.cover, width: double.infinity, height: double.infinity);
    } else {
      image = Image.network(source, key: ValueKey(source), fit: BoxFit.cover, width: double.infinity, height: double.infinity,
        errorBuilder: (_, __, ___) => const ColoredBox(color: Color(0xFF1B3927), child: Center(child: Icon(Icons.broken_image_outlined, color: Colors.white70, size: 30))));
    }
    return GestureDetector(
      onTap: () => widget.onTap(productIndex),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(15),
        child: Stack(fit: StackFit.expand, children: [
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 760),
            switchInCurve: Curves.easeInOutCubic,
            switchOutCurve: Curves.easeInOutCubic,
            transitionBuilder: (child, animation) => FadeTransition(
              opacity: animation,
              child: SlideTransition(
                position: Tween<Offset>(
                  begin: const Offset(.075, 0),
                  end: Offset.zero,
                ).animate(CurvedAnimation(parent: animation, curve: Curves.easeInOutCubic)),
                child: child,
              ),
            ),
            child: KeyedSubtree(
              key: ValueKey('$productIndex-$photoIndex-$source'),
              child: image,
            ),
          ),
          const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.transparent, Color(0xD9000000)]))),
          Positioned(left: 9, right: 7, bottom: 8, child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(item.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w900, shadows: [Shadow(color: Colors.black87, blurRadius: 5)])),
            const SizedBox(height: 2),
            Text(item.price, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Color(0xFFFFFF00), fontSize: 10, fontWeight: FontWeight.w900)),
          ])),
          Positioned(right: 7, top: 7, child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
            decoration: BoxDecoration(color: Colors.black.withOpacity(.48), borderRadius: BorderRadius.circular(12)),
            child: Text('${photoIndex + 1}/${photos.isEmpty ? 1 : photos.length}', style: const TextStyle(color: Colors.white, fontSize: 8, fontWeight: FontWeight.w800)),
          )),
        ]),
      ),
    );
  }

  @override Widget build(BuildContext context) {
    if (widget.items.isEmpty) return const SizedBox.shrink();
    final count = widget.items.length < 4 ? widget.items.length : 4;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Icon(Icons.bolt_rounded, color: _marketGreen, size: 20),
          const SizedBox(width: 6),
          const Expanded(child: Text('Real products in Tanzania', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w900, color: _ink))),
          const Text('Live listings', style: TextStyle(fontSize: 9, color: Colors.black54, fontWeight: FontWeight.w700)),
        ]),
        const SizedBox(height: 8),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: count,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, crossAxisSpacing: 7, mainAxisSpacing: 7, childAspectRatio: 1.42),
          itemBuilder: (context, index) => _tile(context, index),
        ),
      ]),
    );
  }
}
