import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

const _marketGreen = Color(0xFF1EB53A);
const _flagYellow = Color(0xFFFFFF00);
const _ink = Color(0xFF102544);
const _gold = Color(0xFFF2C66D);

class MarketplacePromoBanner extends StatelessWidget {
  final String language;
  final ValueChanged<int> onTap;
  const MarketplacePromoBanner({super.key, required this.language, required this.onTap});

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

  @override
  Widget build(BuildContext context) {
    final item = (messages[language] ?? messages['en']!);
    final offers = offerLabels[language] ?? offerLabels['en']!;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => onTap(0),
          borderRadius: BorderRadius.circular(22),
          child: Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF0B5D1E), _marketGreen, _flagYellow],
              ),
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: _gold.withOpacity(.9), width: 1.4),
              boxShadow: [BoxShadow(color: _ink.withOpacity(.18), blurRadius: 14, offset: const Offset(0, 5))],
            ),
            child: Row(children: [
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
                      onTap: () => onTap(const [3, 1, 2][i]),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
                        decoration: BoxDecoration(color: Colors.white.withOpacity(.96), borderRadius: BorderRadius.circular(16), border: Border.all(color: _gold)),
                        child: Text(offers[i], style: const TextStyle(color: _ink, fontSize: 9, fontWeight: FontWeight.w900)),
                      ),
                    ),
                ]),
              ])),
              const SizedBox(width: 8),
              const Icon(Icons.storefront_rounded, color: Color(0xFFFFE5A3), size: 48),
            ]),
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
      Row(children:[const Icon(Icons.play_circle_fill_rounded,color:_marketGreen,size:21),const SizedBox(width:7),const Text('Live product showcase',style:TextStyle(color:_ink,fontSize:15,fontWeight:FontWeight.w900)),const Spacer(),const Text('Auto preview',style:TextStyle(color:Colors.black54,fontSize:10))]),
      const SizedBox(height:9),
      GestureDetector(onTap:widget.onTap,child:ClipRRect(borderRadius:BorderRadius.circular(20),child:SizedBox(height:206,width:double.infinity,child:Stack(fit:StackFit.expand,children:[
        AnimatedSwitcher(duration:const Duration(milliseconds:420),child:KeyedSubtree(key:ValueKey(item.name+photoIndex.toString()+(video?.value.isInitialized.toString()??'false')),child:media())),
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
    _controller = AnimationController(vsync:this,duration:const Duration(milliseconds:5200))..repeat();
    _scheduleNext();
  }
  void _scheduleNext() {
    Future<void>.delayed(const Duration(milliseconds:5200),() {
      if(!mounted)return;
      setState(()=>_index=(_index+1)%_slides.length);
      _scheduleNext();
    });
  }
  @override void dispose(){_controller.dispose();super.dispose();}
  @override Widget build(BuildContext context) {
    final slide=_slides[_index];
    return Padding(
      padding:const EdgeInsets.fromLTRB(14,3,14,10),
      child:Material(color:Colors.transparent,child:InkWell(
        onTap:widget.onTap,borderRadius:BorderRadius.circular(18),
        child:ClipRRect(borderRadius:BorderRadius.circular(18),child:SizedBox(
          height:142,width:double.infinity,
          child:Stack(fit:StackFit.expand,children:[
            AnimatedSwitcher(duration:const Duration(milliseconds:850),switchInCurve:Curves.easeInOut,child:Image.network(
              slide['image']!,key:ValueKey(slide['image']),fit:BoxFit.cover,
              errorBuilder:(_,__,___)=>const ColoredBox(color:Color(0xFF123D32),child:Center(child:Icon(Icons.storefront_rounded,size:58,color:Colors.white))),
            )),
            const DecoratedBox(decoration:BoxDecoration(gradient:LinearGradient(begin:Alignment.topLeft,end:Alignment.bottomRight,colors:[Color(0xAA071B38),Color(0x220B5D1E),Color(0xCC071B38)]))),
            Positioned.fill(child:IgnorePointer(child:AnimatedBuilder(
              animation:_controller,
              builder:(context,_)=>CustomPaint(painter:_AiNetworkPainter(_controller.value)),
            ))),
            Positioned(right:9,top:31,bottom:9,width:112,child:IgnorePointer(child:AnimatedBuilder(
              animation:_controller,
              builder:(context,_) {
                final t=_controller.value*math.pi*2;
                return Stack(clipBehavior:Clip.none,children:[
                  Positioned(right:4,top:12,child:Transform.rotate(angle:.13+math.sin(t)*.025,child:_MiniProductLayer(image:'https://images.unsplash.com/photo-1555041469-a586c61ea9bc?w=320&auto=format&fit=crop',width:67,height:82))),
                  Positioned(left:1,top:27,child:Transform.translate(offset:Offset(0,math.sin(t+1)*4),child:Transform.rotate(angle:-.12,child:_MiniProductLayer(image:'https://images.unsplash.com/photo-1511707171634-5f897ff02aa9?w=320&auto=format&fit=crop',width:61,height:76)))),
                  Positioned(right:0,bottom:0,child:Transform.translate(offset:Offset(0,math.sin(t+2)*5),child:Transform.rotate(angle:.07,child:_MiniProductLayer(image:'https://images.unsplash.com/photo-1542291026-7eec264c27ff?w=320&auto=format&fit=crop',width:59,height:66)))),
                ]);
              },
            ))),
            Positioned(right:12,top:10,child:Container(
              padding:const EdgeInsets.symmetric(horizontal:8,vertical:4),
              decoration:BoxDecoration(color:const Color(0xFFFFFF00),borderRadius:BorderRadius.circular(14),boxShadow:[BoxShadow(color:const Color(0xFFFFFF00).withOpacity(.4),blurRadius:12)]),
              child:const Text('✦ NEW DEALS',style:TextStyle(color:Color(0xFF183D25),fontSize:9,fontWeight:FontWeight.w900,letterSpacing:.5)),
            )),
            Positioned(left:14,top:10,child:AnimatedBuilder(
              animation:_controller,
              builder:(context,_) {
                final pulse=.48+(.52*((math.sin(_controller.value*math.pi*2)+1)/2));
                return Opacity(opacity:pulse,child:Transform.translate(
                  offset:Offset(0,math.sin(_controller.value*math.pi*2)*2),
                  child:Container(padding:const EdgeInsets.symmetric(horizontal:9,vertical:5),decoration:BoxDecoration(color:const Color(0xFFFFFF00).withOpacity(.92),borderRadius:BorderRadius.circular(18)),
                    child:const Text('WELCOME TO SOKOLINK',style:TextStyle(color:Color(0xFF26320A),fontSize:10,fontWeight:FontWeight.w900,letterSpacing:.8))),
                ));
              },
            )),
            Positioned(left:15,right:108,bottom:12,child:AnimatedSwitcher(
              duration:const Duration(milliseconds:650),
              transitionBuilder:(child,animation)=>FadeTransition(opacity:animation,child:SlideTransition(position:Tween<Offset>(begin:const Offset(0,.12),end:Offset.zero).animate(animation),child:child)),
              child:Column(key:ValueKey(_index),crossAxisAlignment:CrossAxisAlignment.start,mainAxisSize:MainAxisSize.min,children:[
                Text(slide['title']!,style:const TextStyle(color:Colors.white,fontSize:17,fontWeight:FontWeight.w900,shadows:[Shadow(color:Colors.black87,blurRadius:8)])),
                const SizedBox(height:3),
                Text(slide['subtitle']!,maxLines:2,style:const TextStyle(color:Colors.white,fontSize:10,fontWeight:FontWeight.w700,shadows:[Shadow(color:Colors.black87,blurRadius:6)])),
                const SizedBox(height:4),
                const Text('Explore the marketplace  →',style:TextStyle(color:Color(0xFFFFFF00),fontSize:11,fontWeight:FontWeight.w900)),
              ]),
            )),
            // Keep the slide indicator in the lower-right corner. The top-right
            // corner is reserved for the NEW DEALS badge so the two never overlap.
            Positioned(right:12,bottom:14,child:Row(mainAxisSize:MainAxisSize.min,children:List<Widget>.generate(_slides.length,(i)=>Container(
              width:i==_index?16:5,height:5,margin:const EdgeInsets.only(left:4),
              decoration:BoxDecoration(color:Colors.white.withOpacity(i==_index?1:.5),borderRadius:BorderRadius.circular(8)),
            )))),
          ]),
        )),
      )),
    );
  }
}

class _MiniProductLayer extends StatelessWidget {
  final String image;
  final double width;
  final double height;
  const _MiniProductLayer({required this.image,required this.width,required this.height});
  @override Widget build(BuildContext context)=>Container(
    width:width,height:height,
    decoration:BoxDecoration(color:Colors.white,borderRadius:BorderRadius.circular(12),border:Border.all(color:const Color(0xFFFFFF00),width:2),boxShadow:[BoxShadow(color:Colors.black.withOpacity(.35),blurRadius:12,offset:const Offset(0,5))]),
    padding:const EdgeInsets.all(3),
    child:ClipRRect(borderRadius:BorderRadius.circular(8),child:Image.network(image,fit:BoxFit.cover,errorBuilder:(_,__,___)=>const ColoredBox(color:Color(0xFF1EB53A),child:Icon(Icons.shopping_bag_rounded,color:Colors.white,size:24)))),
  );
}

class _FloatingProductIcon extends StatelessWidget {
  final IconData icon; final int delay;
  const _FloatingProductIcon({required this.icon,required this.delay});
  @override Widget build(BuildContext context)=>Container(
    width:29,height:29,decoration:BoxDecoration(color:Colors.white.withOpacity(.88),borderRadius:BorderRadius.circular(9),border:Border.all(color:const Color(0xFFFFFF00),width:1.2)),
    child:Icon(icon,size:16,color:const Color(0xFF0B5D1E)),
  );
}

class _AiNetworkPainter extends CustomPainter {
  final double progress;
  const _AiNetworkPainter(this.progress);
  @override
  void paint(Canvas canvas, Size size) {
    final points=<Offset>[];
    for(var i=0;i<18;i++){
      final x=((i*37)%101)/100*size.width;
      final baseY=((i*53)%97)/100*size.height;
      final y=baseY+math.sin(progress*math.pi*2+i*.8)*10;
      points.add(Offset(x,y));
    }
    final line=Paint()..color=const Color(0xFF8CF4D0).withOpacity(.23)..strokeWidth=1;
    for(var i=0;i<points.length;i++){
      for(var j=i+1;j<points.length;j++){
        if((points[i]-points[j]).distance<size.width*.24) canvas.drawLine(points[i],points[j],line);
      }
    }
    for(var i=0;i<points.length;i++){
      final radius=2.0+((math.sin(progress*math.pi*2+i)*.5+.5)*2.2);
      final glow=Paint()..color=const Color(0xFFB9FFE5).withOpacity(.28)..maskFilter=const MaskFilter.blur(BlurStyle.normal,5);
      final dot=Paint()..color=const Color(0xFFFFFF00).withOpacity(.8);
      canvas.drawCircle(points[i],radius+3,glow);
      canvas.drawCircle(points[i],radius,dot);
    }
  }
  @override bool shouldRepaint(covariant _AiNetworkPainter oldDelegate)=>oldDelegate.progress!=progress;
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
  @override void initState(){super.initState();Future<void>.delayed(const Duration(milliseconds:2400),_advance);}
  void _advance(){if(!mounted)return;setState(()=>_index=(_index+1)%_items.length);Future<void>.delayed(const Duration(milliseconds:2400),_advance);}
  @override Widget build(BuildContext context){
    final item=_items[_index];
    return Padding(padding:const EdgeInsets.fromLTRB(16,0,16,14),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      const Padding(padding:EdgeInsets.only(bottom:9),child:Text('Explore products across every category',style:TextStyle(fontSize:15,fontWeight:FontWeight.w900,color:Color(0xFF26320A)))),
      ClipRRect(borderRadius:BorderRadius.circular(18),child:SizedBox(height:148,width:double.infinity,child:Stack(fit:StackFit.expand,children:[
        AnimatedSwitcher(duration:const Duration(milliseconds:420),child:Image.network(item['image']!,key:ValueKey(item['image']),fit:BoxFit.cover,errorBuilder:(_,__,___)=>const ColoredBox(color:Color(0xFF808000),child:Icon(Icons.shopping_bag,color:Colors.white,size:48)))),
        const DecoratedBox(decoration:BoxDecoration(gradient:LinearGradient(begin:Alignment.center,end:Alignment.bottomCenter,colors:[Colors.transparent,Color(0xCC000000)]))),
        Positioned(left:14,bottom:13,child:Text(item['title']!,style:const TextStyle(color:Colors.white,fontSize:17,fontWeight:FontWeight.w900))),
        Positioned(right:12,top:12,child:Container(padding:const EdgeInsets.symmetric(horizontal:9,vertical:5),decoration:BoxDecoration(color:const Color(0xFFFFFF00),borderRadius:BorderRadius.circular(15)),child:Text('${_index+1} / ${_items.length}',style:const TextStyle(color:Color(0xFF26320A),fontSize:10,fontWeight:FontWeight.w900)))),
      ]))),
    ]));
  }
}
