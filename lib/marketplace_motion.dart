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
  @override void initState() { super.initState(); c = AnimationController(vsync: this, duration: const Duration(seconds: 11))..repeat(); }
  @override void dispose() { c.dispose(); super.dispose(); }
  @override Widget build(BuildContext context) => IgnorePointer(child: AnimatedBuilder(
    animation: c, builder: (_, __) => CustomPaint(painter: _BackdropPainter(c.value, widget.style), child: const SizedBox.expand())));
}
class _BackdropPainter extends CustomPainter {
  final double t; final int style;
  const _BackdropPainter(this.t, this.style);
  void _fish(Canvas canvas, Offset center, double scale, double phase, Color color) {
    canvas.save();
    canvas.translate(center.dx, center.dy + math.sin(phase) * 7 * scale);
    canvas.rotate(math.sin(phase * .7) * .08);
    canvas.scale(scale);
    final body = Path()
      ..moveTo(-30, 0)..quadraticBezierTo(-8, -21, 20, -4)
      ..quadraticBezierTo(30, 0, 20, 4)..quadraticBezierTo(-8, 21, -30, 0)..close();
    canvas.drawPath(body, Paint()..color = color.withOpacity(.30));
    final tail = Path()..moveTo(-27,0)..lineTo(-43,-13)..lineTo(-41,0)..lineTo(-43,13)..close();
    canvas.drawPath(tail, Paint()..color = color.withOpacity(.25));
    canvas.drawCircle(const Offset(13,-3), 2.1, Paint()..color = Colors.white.withOpacity(.7));
    canvas.restore();
  }
  @override void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(rect, Paint()..shader = const LinearGradient(
      begin: Alignment.topLeft, end: Alignment.bottomRight,
      colors: [Color(0xFFE6FAFF), Color(0xFFEAF8F6), Color(0xFFF5FCFF)]
    ).createShader(rect));
    final wave = t * math.pi * 2;
    for (var layer=0; layer<3; layer++) {
      final path=Path()..moveTo(0,size.height*(.20+layer*.24));
      path.cubicTo(size.width*(.28+.04*math.sin(wave+layer)),size.height*(.10+layer*.24),
        size.width*(.68+.05*math.cos(wave+layer)),size.height*(.32+layer*.24),
        size.width,size.height*(.18+layer*.24));
      path.lineTo(size.width,size.height);
      path.lineTo(0,size.height); path.close();
      canvas.drawPath(path,Paint()..color=[const Color(0xFF70D5E5),const Color(0xFF56BFD5),const Color(0xFF9CE5E6)][layer].withOpacity(.045));
    }
    // Slow drifting fish silhouettes create a calm aquarium effect without obscuring listings.
    _fish(canvas,Offset(size.width*(.18+.16*math.sin(wave*.35)),size.height*.23),.72,wave*.55, const Color(0xFF168DAA));
    _fish(canvas,Offset(size.width*(.78+.12*math.cos(wave*.28)),size.height*.57),.54,wave*.42, const Color(0xFF087F8C));
    _fish(canvas,Offset(size.width*(.48+.18*math.sin(wave*.22+2)),size.height*.84),.40,wave*.32, const Color(0xFF2A9DB0));
    for (var i=0;i<22;i++) {
      final x=size.width*((i*.173+t*(.035+(i%4)*.009))%1);
      final y=size.height*(1-((i*.137+t*(.10+(i%3)*.018))%1));
      final radius=2.2+(i%4)*1.35;
      canvas.drawCircle(Offset(x,y),radius,Paint()..color=Colors.white.withOpacity(.52));
      canvas.drawCircle(Offset(x,y),radius,Paint()..style=PaintingStyle.stroke..strokeWidth=1..color=const Color(0xFF40AFC1).withOpacity(.22));
      canvas.drawCircle(Offset(x-radius*.28,y-radius*.28),radius*.22,Paint()..color=Colors.white.withOpacity(.7));
    }
    final shimmer=Paint()..shader=LinearGradient(colors:[Colors.transparent,Colors.white.withOpacity(.16),Colors.transparent]).createShader(Rect.fromLTWH(size.width*(.2+.12*math.sin(wave)),0,size.width*.28,size.height));
    canvas.drawRect(rect,shimmer);
  }
  @override bool shouldRepaint(covariant _BackdropPainter old)=>old.t!=t||old.style!=style;
}

class MarketplacePromoBanner extends StatefulWidget {
  final String language; final VoidCallback onTap;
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
          onTap: widget.onTap,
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
        AnimatedSwitcher(duration:const Duration(milliseconds:420),child:KeyedSubtree(key:ValueKey(item.name+photoIndex.toString()+(video?.value.isInitialized.toString()??'false')),child:media())),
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
  late final AnimationController controller;
  static const productPhotos = <String>[
    'https://images.unsplash.com/photo-1511707171634-5f897ff02aa9?w=420&auto=format&fit=crop',
    'https://images.unsplash.com/photo-1555041469-a586c61ea9bc?w=420&auto=format&fit=crop',
    'https://images.unsplash.com/photo-1593359677879-a4bb92f829d1?w=420&auto=format&fit=crop',
    'https://images.unsplash.com/photo-1553062407-98eeb64c6a62?w=420&auto=format&fit=crop',
    'https://images.unsplash.com/photo-1570222094114-d054a817e56b?w=420&auto=format&fit=crop',
    'https://images.unsplash.com/photo-1523275335684-37898b6baf30?w=420&auto=format&fit=crop',
  ];
  @override void initState() { super.initState(); controller = AnimationController(vsync: this, duration: const Duration(milliseconds: 4200))..repeat(); }
  @override void dispose() { controller.dispose(); super.dispose(); }
  @override Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 5, 16, 14),
    child: Material(color: Colors.transparent, child: InkWell(
      onTap: widget.onTap, borderRadius: BorderRadius.circular(24),
      child: AnimatedBuilder(animation: controller, builder: (context, _) {
        final t=controller.value;
        return Container(height:190,decoration:BoxDecoration(
          gradient:const LinearGradient(begin:Alignment.topLeft,end:Alignment.bottomRight,colors:[Color(0xFF082B50),Color(0xFF087D91),Color(0xFF13A89B)]),
          borderRadius:BorderRadius.circular(24),border:Border.all(color:_gold.withOpacity(.9),width:1.3),
          boxShadow:[BoxShadow(color:_ink.withOpacity(.22),blurRadius:22,offset:const Offset(0,9))]),
          child:Stack(clipBehavior:Clip.hardEdge,children:[
            Positioned(left:17,top:17,right:145,child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
              const Text('WELCOME TO SOKOLINK',style:TextStyle(color:Color(0xFFFFE5A3),fontSize:10,fontWeight:FontWeight.w900,letterSpacing:.8)),
              const SizedBox(height:9),
              const Text('Real products. Real people. Great deals.',style:TextStyle(color:Colors.white,fontSize:18,height:1.14,fontWeight:FontWeight.w900)),
              const SizedBox(height:8),
              const Text('Shop local. Sell more. Discover Tanzania.',style:TextStyle(color:Colors.white70,fontSize:10.5)),
              const SizedBox(height:12),
              Container(padding:const EdgeInsets.symmetric(horizontal:11,vertical:7),decoration:BoxDecoration(color:Colors.white,borderRadius:BorderRadius.circular(18)),
                child:const Text('Explore marketplace  ›',style:TextStyle(color:_ink,fontSize:10,fontWeight:FontWeight.w900))),
            ])),
            for(var i=0;i<productPhotos.length;i++)
              Positioned(
                right:8+(i%2)*66,
                top:12+(i~/2)*55+7*math.sin(t*math.pi*2+i*.8),
                child:Transform.rotate(angle:.045*math.sin(t*math.pi*2+i),child:Container(
                  width:58,height:48,clipBehavior:Clip.antiAlias,
                  decoration:BoxDecoration(color:Colors.white,borderRadius:BorderRadius.circular(11),
                    border:Border.all(color:Colors.white.withOpacity(.8),width:1.5),
                    boxShadow:[BoxShadow(color:Colors.black.withOpacity(.22),blurRadius:10,offset:const Offset(0,4))]),
                  child:Image.network(productPhotos[i],fit:BoxFit.cover,
                    errorBuilder:(_,__,___)=>const ColoredBox(color:Color(0xFFE7F3F5),child:Icon(Icons.photo_outlined,color:_blue))),
                )),
              ),
            Positioned(right:12,bottom:8,child:Text('🇹🇿',style:TextStyle(fontSize:18,shadows:[Shadow(color:Colors.black.withOpacity(.2),blurRadius:5)]))),
          ]));
      }),
    )),
  );
}
