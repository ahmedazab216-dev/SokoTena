import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class SellerShopManagementPage extends StatefulWidget {
  const SellerShopManagementPage({super.key, this.languageCode='en'});
  final String languageCode;
  @override State<SellerShopManagementPage> createState()=>_SellerShopManagementPageState();
}
class _SellerShopManagementPageState extends State<SellerShopManagementPage>{
  final db=Supabase.instance.client, picker=ImagePicker();
  final name=TextEditingController(),category=TextEditingController(),description=TextEditingController(),city=TextEditingController(),area=TextEditingController(),department=TextEditingController(),shelfTitle=TextEditingController(),shelfCaption=TextEditingController(),shelfPrices=TextEditingController();
  bool loading=true,busy=false,isPublic=false;
  String? logo,banner,departmentId;
  List<String> gallery=[];
  List<Map<String,dynamic>> departments=[],shelves=[];
  String get uid=>db.auth.currentUser!.id;
  @override void initState(){super.initState();load();}
  @override void dispose(){for(final c in [name,category,description,city,area,department,shelfTitle,shelfCaption,shelfPrices]){c.dispose();}super.dispose();}
  void note(String s){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(s)));}
  Future<void> load()async{
    try{
      final p=await db.from('seller_business_profiles').select().eq('id',uid).maybeSingle();
      if(p!=null){name.text=p['business_name']??'';category.text=p['business_category']??'';description.text=p['description']??'';city.text=p['city']??'';area.text=p['area']??'';logo=p['avatar_url'];banner=p['banner_url'];gallery=List<String>.from(p['gallery_urls']??[]);isPublic=p['is_public']==true;}
      final d=await db.from('seller_shop_departments').select().eq('seller_id',uid).order('sort_order');
      final sh=await db.from('seller_shop_shelves').select().eq('seller_id',uid).order('sort_order');
      if(mounted)setState((){departments=List<Map<String,dynamic>>.from(d);shelves=List<Map<String,dynamic>>.from(sh);loading=false;});
    }catch(e){if(mounted)setState(()=>loading=false);note('Could not load My Shop: $e');}
  }
  Future<String> upload(XFile f,String folder)async{
    final b=await f.readAsBytes();if(b.length>12*1024*1024)throw Exception('Image must be under 12 MB.');
    final ext=f.name.split('.').last.toLowerCase();final mime=ext=='png'?'image/png':ext=='webp'?'image/webp':'image/jpeg';
    final path='$uid/$folder/${DateTime.now().microsecondsSinceEpoch}.${ext=='png'?'png':ext=='webp'?'webp':'jpg'}';
    await db.storage.from('sokotena-shop-media').uploadBinary(path,b,fileOptions:FileOptions(contentType:mime));
    return db.storage.from('sokotena-shop-media').getPublicUrl(path);
  }
  Future<void> pickBrand(String kind)async{
    final f=await picker.pickImage(source:ImageSource.gallery,imageQuality:85,maxWidth:1800);if(f==null)return;
    try{final u=await upload(f,kind);setState(()=>kind=='logo'?logo=u:banner=u);}catch(e){note('Upload failed: $e');}
  }
  Future<void> pickGallery()async{
    final files=await picker.pickMultiImage(imageQuality:82,maxWidth:1600);
    if(files.isEmpty)return;
    try{
      final urls=<String>[];
      for(final file in files.take(8-gallery.length)){urls.add(await upload(file,'gallery'));}
      if(mounted)setState(()=>gallery.addAll(urls));
    }catch(e){note('Could not upload shop photos: $e');}
  }
  Future<void> saveProfile()async{
    if([name.text,category.text,city.text,area.text].any((v)=>v.trim().isEmpty)){note('Enter shop name, business type, city and area.');return;}
    setState(()=>busy=true);
    try{await db.from('seller_business_profiles').upsert({'id':uid,'business_name':name.text.trim(),'business_category':category.text.trim(),'description':description.text.trim(),'country_code':'TZ','city':city.text.trim(),'area':area.text.trim(),'avatar_url':logo,'avatar_icon':'storefront','banner_url':banner,'gallery_urls':gallery,'is_public':isPublic},onConflict:'id');note('Shop profile saved.');}
    catch(e){note('Save failed: $e');}finally{if(mounted)setState(()=>busy=false);}
  }
  Future<void> addDepartment()async{
    if(department.text.trim().isEmpty)return;
    try{await db.from('seller_shop_departments').insert({'seller_id':uid,'name':department.text.trim(),'sort_order':departments.length});department.clear();await load();}
    catch(e){note('Could not add section: $e');}
  }
  Future<void> addShelf()async{
    final f=await picker.pickImage(source:ImageSource.gallery,imageQuality:88,maxWidth:2200);if(f==null)return;
    shelfTitle.text='Shop shelf';shelfCaption.clear();shelfPrices.clear();
    if(!mounted)return;
    final choice=await showModalBottomSheet<String>(context:context,builder:(c)=>SafeArea(child:Padding(padding:const EdgeInsets.all(18),child:Column(mainAxisSize:MainAxisSize.min,children:[
      const Text('Would you like to publish the shelf photo as-is, or ask AI to identify individual products?'),
      const SizedBox(height:12),
      ListTile(leading:const Icon(Icons.auto_awesome),title:const Text('Ask AI to identify products'),onTap:()=>Navigator.pop(c,'ai')),
      ListTile(leading:const Icon(Icons.photo),title:const Text('Publish the whole shelf photo'),onTap:()=>Navigator.pop(c,'photo')),
    ]))));
    if(choice==null)return;
    if(choice=='ai'){await analyzeShelf(f);return;}
    await shelfDetails(f);
  }
  Future<void> shelfDetails(XFile f)async{
    final ok=await showDialog<bool>(context:context,builder:(c)=>AlertDialog(title:const Text('Shelf details'),content:Column(mainAxisSize:MainAxisSize.min,children:[TextField(controller:shelfTitle,decoration:const InputDecoration(labelText:'Shelf name')),TextField(controller:shelfCaption,decoration:const InputDecoration(labelText:'Caption')),TextField(controller:shelfPrices,maxLines:3,decoration:const InputDecoration(labelText:'Price labels (one item per line)',hintText:'Samsung A15 — TZS 280,000'))]),actions:[TextButton(onPressed:()=>Navigator.pop(c,false),child:const Text('Cancel')),FilledButton(onPressed:()=>Navigator.pop(c,true),child:const Text('Save shelf'))]));
    if(ok!=true)return;
    try{final url=await upload(f,'shelves');await db.from('seller_shop_shelves').insert({'seller_id':uid,'department_id':departmentId,'title':shelfTitle.text.trim().isEmpty?'Shop shelf':shelfTitle.text.trim(),'caption':shelfCaption.text.trim(),'image_url':url,'price_notes':shelfPrices.text.split('\n').map((v)=>v.trim()).where((v)=>v.isNotEmpty).toList(),'sort_order':shelves.length});await load();}
    catch(e){note('Could not save shelf: $e');}
  }
  Future<void> analyzeShelf(XFile f)async{
    setState(()=>busy=true);
    try{
      final bytes=await f.readAsBytes();if(bytes.length>4*1024*1024)throw Exception('Choose a shelf photo under 4 MB.');
      final ext=f.name.split('.').last.toLowerCase();final mime=ext=='png'?'image/png':ext=='webp'?'image/webp':'image/jpeg';
      final res=await db.functions.invoke('sokolink-marketplace-ai',body:{'mode':'shelf_parse','language':widget.languageCode,'categories':['Phones & Tablets','Electronics','Home Appliances','Furniture','Fashion','Tools','Other'],'image':{'mime':mime,'data':base64Encode(bytes)}});
      final data=Map<String,dynamic>.from(res.data as Map);final found=List<Map<String,dynamic>>.from((data['products'] as List? ?? []).map((x)=>Map<String,dynamic>.from(x)));
      if(found.isEmpty){note('AI could not separate products reliably. You can keep the whole shelf photo.');await shelfDetails(f);return;}
      await reviewAndDraft(f,bytes,found);
    }catch(e){note('AI shelf helper is unavailable: $e');await shelfDetails(f);}
    finally{if(mounted)setState(()=>busy=false);}
  }
  Future<void> reviewAndDraft(XFile original,List<int> bytes,List<Map<String,dynamic>> found)async{
    final decoded=img.decodeImage(Uint8List.fromList(bytes));if(decoded==null)throw Exception('Could not decode the shelf image.');
    final crops=<Uint8List>[];
    for(final item in found){
      final box=Map<String,dynamic>.from(item['box'] as Map);
      final x=(box['x'] as num).toDouble(),y=(box['y'] as num).toDouble(),w=(box['width'] as num).toDouble(),h=(box['height'] as num).toDouble();
      final left=(x*decoded.width).floor().clamp(0,decoded.width-1),top=(y*decoded.height).floor().clamp(0,decoded.height-1);
      final right=((x+w)*decoded.width).ceil().clamp(left+1,decoded.width),bottom=((y+h)*decoded.height).ceil().clamp(top+1,decoded.height);
      crops.add(Uint8List.fromList(img.encodeJpg(img.copyCrop(decoded,x:left,y:top,width:right-left,height:bottom-top),quality:88)));
    }
    final titles=found.map((p)=>TextEditingController(text:p['title']?.toString()??'Product')).toList();
    final prices=found.map((_)=>TextEditingController()).toList();final selected=List<bool>.filled(found.length,true);
    final accepted=await showDialog<List<int>>(context:context,barrierDismissible:false,builder:(c)=>StatefulBuilder(builder:(c,refresh)=>AlertDialog(
      title:const Text('Review AI suggestions'),
      content:SizedBox(width:480,height:MediaQuery.of(c).size.height*.62,child:ListView(children:[
        const Text('Check each crop. AI does not guess prices. Enter your own price or leave it blank. Nothing is published automatically.'),
        for(var i=0;i<found.length;i++)Card(child:Padding(padding:const EdgeInsets.all(8),child:Column(children:[
          Image.memory(crops[i],height:105,fit:BoxFit.contain),
          CheckboxListTile(value:selected[i],onChanged:(v)=>refresh(()=>selected[i]=v??false),title:Text('Item ${i+1} • ${found[i]['confidence']??'low'} confidence')),
          TextField(controller:titles[i],decoration:const InputDecoration(labelText:'Product title')),
          TextField(controller:prices[i],keyboardType:TextInputType.number,decoration:InputDecoration(labelText:'Your price (TZS, optional)',helperText:found[i]['price_text']==null?'No readable shelf price detected':'Visible tag text: ${found[i]['price_text']}')),
        ]))),
      ])),
      actions:[TextButton(onPressed:()=>Navigator.pop(c,null),child:const Text('Cancel')),FilledButton(onPressed:()=>Navigator.pop(c,List.generate(found.length,(i)=>i).where((i)=>selected[i]).toList()),child:const Text('Create drafts'))],
    )));
    if(accepted==null||accepted.isEmpty){for(final c in [...titles,...prices]){c.dispose();}return;}
    final sourcePath='$uid/shelf-source/${DateTime.now().microsecondsSinceEpoch}.jpg';
    await db.storage.from('sokotena-ai-drafts').uploadBinary(sourcePath,Uint8List.fromList(img.encodeJpg(decoded,quality:90)),fileOptions:const FileOptions(contentType:'image/jpeg'));
    var created=0;
    for(final i in accepted){
      final path='$uid/shelf-drafts/${DateTime.now().microsecondsSinceEpoch}_$i.jpg';
      await db.storage.from('sokotena-ai-drafts').uploadBinary(path,crops[i],fileOptions:const FileOptions(contentType:'image/jpeg'));
      final price=int.tryParse(prices[i].text.replaceAll(',','').trim());
      await db.from('seller_ai_listing_drafts').insert({
        'seller_id':uid,'input_language':widget.languageCode,'source_image_paths':[path,sourcePath],
        'product_category':(found[i]['category']??'Other').toString(),
        'suggested_title':titles[i].text.trim().isEmpty?'Product from shop shelf':titles[i].text.trim(),
        'suggested_description':'Draft extracted from a seller-reviewed crop of a shop shelf photo. Complete all details before publishing.',
        'suggested_price_tzs':price,'missing_details':price==null?['price','condition','location']:['condition','location'],
        'seller_edits':{'source':'shop_shelf_ai','seller_confirmed_crop':true,'visible_price_text':found[i]['price_text']},
      });
      created++;
    }
    await shelfDetails(original);note('$created drafts created. Complete and publish each one yourself.');
    for(final c in [...titles,...prices]){c.dispose();}
  }
  @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('My Shop')),body:loading?const Center(child:CircularProgressIndicator()):ListView(padding:const EdgeInsets.all(16),children:[
    Text('Shop identity',style:Theme.of(context).textTheme.titleLarge),
    if(banner!=null)Image.network(banner!,height:120,fit:BoxFit.cover),
    OutlinedButton.icon(onPressed:()=>pickBrand('banner'),icon:const Icon(Icons.panorama),label:const Text('Shop signboard / banner')),
    Row(children:[if(logo!=null)CircleAvatar(backgroundImage:NetworkImage(logo!)),OutlinedButton.icon(onPressed:()=>pickBrand('logo'),icon:const Icon(Icons.store),label:const Text('Shop logo'))]),
    OutlinedButton.icon(onPressed:pickGallery,icon:const Icon(Icons.photo_library_outlined),label:Text('Add shop photos (${gallery.length}/8)')),
    if(gallery.isNotEmpty)SizedBox(height:84,child:ListView(scrollDirection:Axis.horizontal,children:gallery.asMap().entries.map((e)=>Padding(padding:const EdgeInsets.only(right:8),child:Stack(children:[Image.network(e.value,width:84,height:84,fit:BoxFit.cover),Positioned(right:0,top:0,child:IconButton(onPressed:()=>setState(()=>gallery.removeAt(e.key)),icon:const Icon(Icons.cancel,color:Colors.white,size:18)))]))).toList())),
    TextField(controller:name,decoration:const InputDecoration(labelText:'Shop name')),
    TextField(controller:category,decoration:const InputDecoration(labelText:'Business category')),
    TextField(controller:description,maxLines:3,decoration:const InputDecoration(labelText:'Description')),
    Row(children:[Expanded(child:TextField(controller:city,decoration:const InputDecoration(labelText:'City / Region'))),const SizedBox(width:8),Expanded(child:TextField(controller:area,decoration:const InputDecoration(labelText:'Area')))]),
    SwitchListTile(value:isPublic,onChanged:(v)=>setState(()=>isPublic=v),title:const Text('Visible to buyers')),
    FilledButton(onPressed:busy?null:saveProfile,child:Text(busy?'Working…':'Save shop')),
    const Divider(),
    Text('Departments',style:Theme.of(context).textTheme.titleLarge),
    Row(children:[Expanded(child:TextField(controller:department,decoration:const InputDecoration(hintText:'Phones, Tablets, Accessories…'))),IconButton(onPressed:addDepartment,icon:const Icon(Icons.add_circle))]),
    Wrap(spacing:6,children:departments.map((d)=>ChoiceChip(label:Text(d['name'].toString()),selected:departmentId==d['id'].toString(),onSelected:(_)=>setState(()=>departmentId=d['id'].toString()))).toList()),
    const Divider(),
    Text('Shelf gallery',style:Theme.of(context).textTheme.titleLarge),
    const Text('Photograph a complete shelf. AI can suggest separate product crops; you review and set prices before drafts are created.'),
    FilledButton.icon(onPressed:busy?null:addShelf,icon:const Icon(Icons.add_a_photo),label:Text(busy?'Analyzing…':'Add shelf photo')),
    ...shelves.map((s)=>Card(child:Column(children:[Image.network(s['image_url'].toString(),height:150,width:double.infinity,fit:BoxFit.cover),ListTile(title:Text(s['title'].toString()),subtitle:Text(s['caption']??''),trailing:IconButton(icon:const Icon(Icons.delete_outline),onPressed:()async{await db.from('seller_shop_shelves').delete().eq('id',s['id']).eq('seller_id',uid);await load();}))]))),
  ]));
}
