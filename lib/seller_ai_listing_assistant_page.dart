import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'ai_assistant_page.dart';

class SellerAiListingAssistantPage extends StatefulWidget {
  const SellerAiListingAssistantPage({super.key, this.languageCode = 'en'});
  final String languageCode;

  @override
  State<SellerAiListingAssistantPage> createState() => _SellerAiListingAssistantPageState();
}

class _SellerAiListingAssistantPageState extends State<SellerAiListingAssistantPage> {
  final _db = Supabase.instance.client;
  final _picker = ImagePicker();
  final _title = TextEditingController();
  final _description = TextEditingController();
  final List<XFile> _photos = [];
  final List<String> _categories = const [
    'Electronics', 'Phones & Accessories', 'Computers', 'Home & Furniture',
    'Fashion', 'Shoes & Bags', 'Vehicles & Parts', 'Home Appliances',
    'Sports & Outdoors', 'Tools & Equipment', 'Baby & Kids', 'Other',
  ];
  String _category = 'Other';
  bool _generating = false;
  bool _saving = false;
  bool _generated = false;
  bool _manualFallback = false;
  String? _error;

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _pickPhotos() async {
    try {
      final selected = await _picker.pickMultiImage(imageQuality: 72, maxWidth: 1600, maxHeight: 1600);
      if (!mounted || selected.isEmpty) return;
      setState(() {
        _photos
          ..clear()
          ..addAll(selected.take(3));
        _generated = false;
        _error = null;
      });
      if (selected.length > 3 && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('The AI assistant uses up to three photos.')));
      }
    } catch (e) {
      if (mounted) setState(() => _error = 'Could not open your photos. Please try again.');
    }
  }

  Future<bool> _hasSellerAccess() async {
    final user = _db.auth.currentUser;
    if (user == null) return false;
    final profile = await _db.from('profiles').select('role').eq('id', user.id).maybeSingle();
    return profile?['role']?.toString() == 'seller';
  }

  String _mime(String name) {
    final ext = name.split('.').last.toLowerCase();
    if (ext == 'png') return 'image/png';
    if (ext == 'webp') return 'image/webp';
    return 'image/jpeg';
  }

  Future<void> _generate() async {
    final user = _db.auth.currentUser;
    if (user == null) {
      setState(() => _error = 'Please sign in before creating a listing draft.');
      return;
    }
    if (!await _hasSellerAccess()) {
      setState(() => _error = 'Seller access must be approved before you can create listing drafts.');
      return;
    }
    if (_photos.isEmpty) {
      setState(() => _error = 'Choose at least one clear product photo.');
      return;
    }
    setState(() { _generating = true; _error = null; _generated = false; _manualFallback = false; });
    try {
      final images = <Map<String, String>>[];
      for (final photo in _photos) {
        final bytes = await photo.readAsBytes();
        if (bytes.length > 4 * 1024 * 1024) {
          throw Exception('Each photo must be smaller than 4 MB. Choose a smaller image.');
        }
        images.add({'mime': _mime(photo.name), 'data': base64Encode(bytes)});
      }
      final result = await _db.functions.invoke('sokolink-marketplace-ai', body: {
        'mode': 'listing_draft',
        'language': ['en', 'sw', 'ar', 'fr'].contains(widget.languageCode) ? widget.languageCode : 'en',
        'categories': _categories,
        'images': images,
      });
      final data = result.data;
      if (data is! Map || data['title'] is! String || data['description'] is! String || data['category'] is! String) {
        throw Exception(data is Map ? (data['error'] ?? 'The AI returned an incomplete draft.') : 'Unexpected AI response.');
      }
      setState(() {
        _title.text = data['title'].toString();
        _description.text = data['description'].toString();
        _category = _categories.contains(data['category']) ? data['category'].toString() : 'Other';
        _generated = true;
      });
    } catch (e) {
      final message = e.toString();
      final serviceUnavailable = message.contains('status: 503') ||
          message.contains('AI_CREDITS_EXHAUSTED') ||
          message.toLowerCase().contains('temporarily unavailable');
      setState(() {
        if (serviceUnavailable) {
          _manualFallback = true;
          _error = null;
        } else {
          _error = message.replaceFirst('Exception: ', '');
        }
      });
    } finally {
      if (mounted) setState(() => _generating = false);
    }
  }

  Future<void> _saveDraft() async {
    final user = _db.auth.currentUser;
    if (user == null || _saving) return;
    if (!await _hasSellerAccess()) {
      setState(() => _error = 'Seller access must be approved before you can save listing drafts.');
      return;
    }
    if (_title.text.trim().length < 3 || _description.text.trim().isEmpty || _photos.isEmpty) {
      setState(() => _error = 'Review the title and description and keep at least one photo.');
      return;
    }
    setState(() { _saving = true; _error = null; });
    try {
      final paths = <String>[];
      for (var i = 0; i < _photos.length; i++) {
        final photo = _photos[i];
        final ext = photo.name.contains('.') ? photo.name.split('.').last.toLowerCase() : 'jpg';
        final safeExt = ['jpg', 'jpeg', 'png', 'webp'].contains(ext) ? ext : 'jpg';
        final objectPath = '${user.id}/${DateTime.now().microsecondsSinceEpoch}_$i.$safeExt';
        await _db.storage.from('sokotena-ai-drafts').uploadBinary(
          objectPath,
          await photo.readAsBytes(),
          fileOptions: FileOptions(contentType: _mime(photo.name), upsert: false),
        );
        paths.add(objectPath);
      }
      final savedDraft = await _db.from('seller_ai_listing_drafts').insert({
        'seller_id': user.id,
        'status': 'reviewed',
        'input_language': ['en', 'sw', 'ar', 'fr'].contains(widget.languageCode) ? widget.languageCode : 'en',
        'source_image_paths': paths,
        'product_category': _category,
        'suggested_title': _title.text.trim(),
        'suggested_description': _description.text.trim(),
        'seller_edits': {'reviewed_by_seller': true},
      }).select('id').single();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Draft saved. Continue in the normal listing form to set price and location, then publish for standard review.')));
      Navigator.of(context).pop(<String, dynamic>{
        'draft_id': savedDraft['id'].toString(),
        'title': _title.text.trim(),
        'description': _description.text.trim(),
        'category': _category,
        'photo_paths': _photos.map((photo) => photo.path).toList(),
      });
    } catch (e) {
      if (mounted) setState(() => _error = 'Could not save the draft. Please try again. Your photos may already have uploaded.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('AI listing assistant')),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(child: Padding(padding: const EdgeInsets.all(14), child: Row(children: const [
          Icon(Icons.auto_awesome, color: Color(0xFF1EB53A), size: 30),
          SizedBox(width: 10),
          Expanded(child: Text('Add clear photos and AI will prepare a first draft. Check every detail before saving or publishing.',
            style: TextStyle(fontWeight: FontWeight.w600))),
        ]))),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: _generating || _saving ? null : _pickPhotos,
          icon: const Icon(Icons.add_a_photo_outlined),
          label: Text(_photos.isEmpty ? 'Choose product photos (1–3)' : 'Change photos (${_photos.length}/3)'),
        ),
        if (_photos.isNotEmpty) ...[
          Container(
            margin: const EdgeInsets.only(top:10,bottom:8),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color:const Color(0xFFE8F5E9),borderRadius:BorderRadius.circular(14)),
            child: const Row(children:[
              Icon(Icons.lightbulb_outline,color:Color(0xFF1EB53A)),
              SizedBox(width:8),
              Expanded(child:Text('I can help with your photo. Choose what you need next.',style:TextStyle(fontWeight:FontWeight.w700))),
            ]),
          ),
          Wrap(spacing:8,runSpacing:8,children:[
            ActionChip(avatar:const Icon(Icons.title,size:18),label:const Text('Suggest a title & description'),onPressed:_generating||_saving?null:_generate),
            ActionChip(avatar:const Icon(Icons.price_change_outlined,size:18),label:const Text('Help me choose a price'),onPressed:()=>Navigator.of(context).push(MaterialPageRoute<void>(builder:(_)=>AiAssistantPage(initialPrompt:'I have uploaded product photos in the listing workflow. Help me choose a fair asking price in Tanzanian shillings. Ask me for the product name, model, condition, age and location if needed. Do not invent a market price.')))),
            ActionChip(avatar:const Icon(Icons.checklist,size:18),label:const Text('What details are missing?'),onPressed:()=>Navigator.of(context).push(MaterialPageRoute<void>(builder:(_)=>AiAssistantPage(initialPrompt:'Guide me through the important details to confirm before publishing my product listing: condition, model, included accessories, defects, location and price.')))),
          ]),
        ],
        if (_photos.isNotEmpty) SizedBox(
          height: 112,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: _photos.length,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (_, i) => ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Image.file(File(_photos[i].path), width: 112, height: 112, fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => Container(width: 112, height: 112, color: Colors.black12,
                  child: const Icon(Icons.image_outlined))),
            ),
          ),
        ),
        const SizedBox(height: 12),
        FilledButton.icon(
          onPressed: _generating || _saving ? null : _generate,
          icon: _generating ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Icon(Icons.auto_awesome),
          label: Text(_generating ? 'Preparing your draft...' : 'Generate listing draft'),
        ),
        if (_photos.isNotEmpty) ...[
          const SizedBox(height: 18),
          if (_manualFallback) ...[
            Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: const Color(0xFFE8F5E9), borderRadius: BorderRadius.circular(12)),
              child: const Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Icon(Icons.edit_note, color: Color(0xFF168A32)),
                SizedBox(width: 8),
                Expanded(child: Text('AI drafting is unavailable right now. Continue without AI: enter the title and description below, then save your reviewed draft. Your listing will remain unpublished until the normal review process.', style: TextStyle(fontWeight: FontWeight.w600))),
              ]),
            ),
          ],
          Text(_generated ? 'Review and edit the AI suggestions' : 'Complete your listing details manually', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900)),
          const SizedBox(height: 8),
          TextField(controller: _title, maxLength: 100, decoration: const InputDecoration(labelText: 'Listing title')),
          const SizedBox(height: 8),
          DropdownButtonFormField<String>(
            value: _category,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Category'),
            items: _categories.map((v) => DropdownMenuItem(value: v, child: Text(v))).toList(),
            onChanged: (v) => setState(() { if (v != null) _category = v; }),
          ),
          const SizedBox(height: 8),
          TextField(controller: _description, maxLines: 6, maxLength: 900,
            decoration: const InputDecoration(labelText: 'Description', alignLabelWithHint: true)),
          const Text('AI does not verify the item. Confirm its condition, model, working status and all claims yourself.',
            style: TextStyle(fontSize: 12, color: Colors.black54)),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: _saving ? null : _saveDraft,
            icon: _saving ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Icon(Icons.save_outlined),
            label: Text(_saving ? 'Saving draft...' : (_manualFallback ? 'Save manual draft' : 'Save reviewed draft')),
          ),
        ],
        if (_error != null) Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Text(_error!, style: const TextStyle(color: Colors.red, fontWeight: FontWeight.w600)),
        ),
      ],
    ),
  );
}
