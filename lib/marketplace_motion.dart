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
  @override void initState() { super.initState(); c = AnimationController(vsync: this, duration: const Duration(seconds: 24))..repeat(); }
  @override void dispose() { c.dispose(); super.dispose(); }
  @override Widget build(BuildContext context) => IgnorePointer(child: AnimatedBuilder(
    animation: c,
    builder: (_, __) => CustomPaint(
      painter: _UnderwaterScenePainter(c.value, widget.style),
      child: const SizedBox.expand(),
    ),
  ));
}

class _UnderwaterScenePainter extends CustomPainter {
  final double t;
  final int style;
  _UnderwaterScenePainter(this.t, this.style);
  void bubble(Canvas canvas, double x, double y, double r, double phase) {
    final yy = (y - (t * 190 + phase) % 250);
    final paint = Paint()..color = Colors.white.withOpacity(.48)..style = PaintingStyle.stroke..strokeWidth = 1.4;
    canvas.drawCircle(Offset(x, yy), r, paint);
    canvas.drawCircle(Offset(x-r*.3, yy-r*.3), r*.22, Paint()..color=Colors.white.withOpacity(.6));
  }
  void fish(Canvas canvas, double x, double y, double scale, Color color, bool flip) {
    canvas.save();
    canvas.translate(x,y); canvas.scale(flip ? -scale : scale, scale);
    final p=Paint()..color=color.withOpacity(.88);
    canvas.drawOval(const Rect.fromCenter(center:Offset.zero,width:38,height:19),p);
    final tail=Path()..moveTo(-17,0)..lineTo(-31,-11)..lineTo(-31,11)..close();
    canvas.drawPath(tail,p);
    canvas.drawCircle(const Offset(11,-3),1.8,Paint()..color=const Color(0xFF082D48));
    canvas.drawOval(const Rect.fromCenter(center:Offset(2,0),width:9,height:3),Paint()..color=Colors.white.withOpacity(.25));
    canvas.restore();
  }
  void coral(Canvas canvas, double x, double base, double scale, Color color) {
    final p=Paint()..color=color..strokeWidth=5*scale..strokeCap=StrokeCap.round..style=PaintingStyle.stroke;
    final path=Path()..moveTo(x,base)..lineTo(x,base-30*scale)..lineTo(x-10*scale,base-44*scale)
      ..moveTo(x,base-25*scale)..lineTo(x+12*scale,base-39*scale)
      ..moveTo(x-10*scale,base-44*scale)..lineTo(x-10*scale,base-55*scale)
      ..moveTo(x+12*scale,base-39*scale)..lineTo(x+15*scale,base-51*scale);
    canvas.drawPath(path,p);
  }
  @override void paint(Canvas canvas, Size s) {
    final w=s.width,h=s.height;
    final palettes=[
      [const Color(0xFF063B59),const Color(0xFF087E91),const Color(0xFFB5D9B5)],
      [const Color(0xFF063B68),const Color(0xFF128DAA),const Color(0xFFB9E5D1)],
      [const Color(0xFF07516C),const Color(0xFF25A6B7),const Color(0xFFD3EBCB)],
    ][style.clamp(0,2)];
    final rect=Offset.zero& s;
    canvas.drawRect(rect,Paint()..shader=LinearGradient(begin:Alignment.topCenter,end:Alignment.bottomCenter,colors:palettes).createShader(rect));
    // Moving shafts of sunlight.
    for(var i=0;i<5;i++){
      final x=w*(.08+i*.23)+math.sin(t*math.pi*2+i)*18;
      final path=Path()..moveTo(x,-10)..lineTo(x+30,-10)..lineTo(x+100,h*.72)..lineTo(x+45,h*.72)..close();
      canvas.drawPath(path,Paint()..color=Colors.white.withOpacity(.035));
    }
    for(var i=0;i<13;i++) bubble(canvas,w*((i*37)%97)/100,h*(.35+(i*19%55)/100),2.5+(i%4),i*31.0);
    if(style==0){
      // Coral reef and schools of colorful fish.
      for(var i=0;i<7;i++) fish(canvas,((w+90)*((t*.17+i*.19)%1))-35,h*(.24+(i%3)*.13)+math.sin(t*math.pi*4+i)*12,.55+(i%3)*.13,[const Color(0xFFFFD166),const Color(0xFFFF8A65),const Color(0xFFB8E4FF)][i%3],i.isOdd);
      canvas.drawOval(Rect.fromCenter(center:Offset(w*.5,h*1.03),width:w*1.5,height:h*.34),Paint()..color=const Color(0xFF164F49));
      for(var i=0;i<12;i++) coral(canvas,w*i/11,h*.94, .65+(i%3)*.2,[const Color(0xFFFF8B7B),const Color(0xFFFFC078),const Color(0xFFB78AD6)][i%3]);
      for(var i=0;i<18;i++) canvas.drawCircle(Offset((i*53.0)%w,h*.88+(i%3)*8),3+(i%3),Paint()..color=const Color(0xFF70C8A7));
    } else if(style==1){
      // Sea turtle glides slowly across the middle of the water.
      final x=w*((t*.12+.08)%1), y=h*.56+math.sin(t*math.pi*2)*h*.035;
      canvas.save();canvas.translate(x,y);
      final shell=Paint()..color=const Color(0xFF527B48);
      canvas.drawOval(const Rect.fromCenter(center:Offset.zero,width:76,height:49),shell);
      canvas.drawOval(const Rect.fromCenter(center:Offset.zero,width:55,height:35),Paint()..color=const Color(0xFF9AAE62));
      final limb=Paint()..color=const Color(0xFF8FBF78);
      canvas.drawOval(Rect.fromCenter(center:Offset(-29,-19+math.sin(t*6)*4),width:30,height:13),limb);
      canvas.drawOval(Rect.fromCenter(center:Offset(25,20+math.sin(t*6+1)*4),width:30,height:13),limb);
      canvas.drawCircle(const Offset(43,-2),12,limb);canvas.drawCircle(const Offset(48,-5),2,Paint()..color=Colors.black);
      canvas.restore();
      for(var i=0;i<5;i++){final xx=w*(.15+i*.18);canvas.drawLine(Offset(xx,h),Offset(xx+math.sin(t*3+i)*12,h*.76),Paint()..color=const Color(0xFF3D9B79).withOpacity(.75)..strokeWidth:5..strokeCap=StrokeCap.round);}
    } else {
      // Sunlit tropical lagoon with drifting manta rays and sea grass.
      for(var i=0;i<3;i++){
        final x=w*((t*.09+i*.39)%1),y=h*(.35+i*.13);
        final ray=Path()..moveTo(x-42,y)..quadraticBezierTo(x-10,y-30,x,y-3)..quadraticBezierTo(x+10,y-30,x+42,y)..quadraticBezierTo(x+15,y+22,x,y+8)..quadraticBezierTo(x-15,y+22,x-42,y)..close();
        canvas.drawPath(ray,Paint()..color=const Color(0xFF174F70).withOpacity(.62));
      }
      for(var i=0;i<9;i++){final x=w*i/8;canvas.drawLine(Offset(x,h),Offset(x+math.sin(t*3+i)*14,h*.82),Paint()..color=const Color(0xFF318F79)..strokeWidth:4..strokeCap=StrokeCap.round);}
      canvas.drawCircle(Offset(w*.78,h*.15),h*.11,Paint()..color=const Color(0xFFFFF1B0).withOpacity(.22));
    }
  }
  @override bool shouldRepaint(covariant _UnderwaterScenePainter old) => old.t!=t || old.style!=style;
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
  late final Timer timer;
  int index=0;
  static const products=<List<String>>[
    ['Travel bag','Quality bags for everyday use','https://images.unsplash.com/photo-1553062407-98eeb64c6a62?w=1200&auto=format&fit=crop','Explore bags'],
    ['Modern smartphone','Discover phones available near you','https://images.unsplash.com/photo-1511707171634-5f897ff02aa9?w=1200&auto=format&fit=crop','Explore phones'],
    ['Comfortable sofa','Find furniture for your home','https://images.unsplash.com/photo-1555041469-a586c61ea9bc?w=1200&auto=format&fit=crop','Explore furniture'],
    ['Flat-screen TV','Great local deals on electronics','https://images.unsplash.com/photo-1593359677879-a4bb92f829d1?w=1200&auto=format&fit=crop','Explore electronics'],
    ['Kitchen blender','Useful home appliances at good prices','https://images.unsplash.com/photo-1570222094114-d054a817e56b?w=1200&auto=format&fit=crop','Explore appliances'],
    ['Classic wristwatch','Find accessories from local sellers','https://images.unsplash.com/photo-1523275335684-37898b6baf30?w=1200&auto=format&fit=crop','Explore accessories'],
  ];
  @override void initState(){super.initState();timer=Timer.periodic(const Duration(milliseconds:4800),(_){if(mounted)setState(()=>index=(index+1)%products.length);});}
  @override void dispose(){timer.cancel();super.dispose();}
  @override Widget build(BuildContext context){
    final item=products[index];
    return Padding(
      padding:const EdgeInsets.fromLTRB(16,5,16,14),
      child:Material(color:Colors.transparent,child:InkWell(
        onTap:widget.onTap,borderRadius:BorderRadius.circular(24),
        child:ClipRRect(borderRadius:BorderRadius.circular(24),child:SizedBox(
          height:260,width:double.infinity,
          child:Stack(fit:StackFit.expand,children:[
            AnimatedSwitcher(
              duration:const Duration(milliseconds:900),
              switchInCurve:Curves.easeOutCubic,
              switchOutCurve:Curves.easeInCubic,
              transitionBuilder:(child,animation)=>FadeTransition(opacity:animation,child:SlideTransition(position:Tween<Offset>(begin:const Offset(.10,0),end:Offset.zero).animate(animation),child:ScaleTransition(scale:Tween<double>(begin:1.045,end:1).animate(animation),child:child))),
              child:Image.network(item[2],key:ValueKey(item[2]),fit:BoxFit.cover,width:double.infinity,height:260,
                errorBuilder:(_,__,___)=>const ColoredBox(color:Color(0xFFE5EEF4),child:Center(child:Icon(Icons.image_not_supported_outlined,size:60)))),
            ),
            const DecoratedBox(decoration:BoxDecoration(gradient:LinearGradient(begin:Alignment.topCenter,end:Alignment.bottomCenter,colors:[Color(0x11000000),Color(0x00000000),Color(0xE6000000)]))),
            Positioned(left:16,top:14,child:Container(padding:const EdgeInsets.symmetric(horizontal:11,vertical:7),decoration:BoxDecoration(color:Colors.black.withOpacity(.48),borderRadius:BorderRadius.circular(18)),child:const Text('SOKOLINK • TANZANIA',style:TextStyle(color:Colors.white,fontSize:10,fontWeight:FontWeight.w900,letterSpacing:.8)))),
            Positioned(left:17,right:16,bottom:16,child:AnimatedSwitcher(
              duration:const Duration(milliseconds:450),
              child:Column(key:ValueKey(item[0]),crossAxisAlignment:CrossAxisAlignment.start,mainAxisSize:MainAxisSize.min,children:[
                Text(item[0],style:const TextStyle(color:Colors.white,fontSize:23,fontWeight:FontWeight.w900,shadows:[Shadow(color:Colors.black54,blurRadius:8)])),
                const SizedBox(height:4),
                Text(item[1],maxLines:2,style:const TextStyle(color:Colors.white,fontSize:12,fontWeight:FontWeight.w600,shadows:[Shadow(color:Colors.black54,blurRadius:6)])),
                const SizedBox(height:10),
                Row(children:[Container(padding:const EdgeInsets.symmetric(horizontal:13,vertical:8),decoration:BoxDecoration(color:const Color(0xFFF2C66D),borderRadius:BorderRadius.circular(18)),child:Row(mainAxisSize:MainAxisSize.min,children:[Text(item[3],style:const TextStyle(color:Color(0xFF102544),fontWeight:FontWeight.w900,fontSize:11)),const SizedBox(width:6),const Icon(Icons.arrow_forward_rounded,color:Color(0xFF102544),size:15)])),const Spacer(),Text('${index+1} / ${products.length}',style:const TextStyle(color:Colors.white,fontSize:11,fontWeight:FontWeight.w800))]),
              ]),
            )),
          ]),
        )),
      )),
    );
  }
}
