import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class MarketplaceReportDialog {
  static Future<bool> show(BuildContext context, {required String targetType, String? productId, String? reportedUserId}) async {
    final db = Supabase.instance.client;
    final user = db.auth.currentUser;
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Sign in before submitting a report.')));
      return false;
    }
    if ((targetType == 'listing' && (productId == null || productId.isEmpty)) || (targetType == 'account' && (reportedUserId == null || reportedUserId.isEmpty))) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('The item or account to report could not be identified.')));
      return false;
    }
    String reason = targetType == 'listing' ? 'Suspicious or misleading listing' : 'Suspected scam or fraud';
    final details = TextEditingController();
    final form = GlobalKey<FormState>();
    final reasons = targetType == 'listing'
      ? ['Suspicious or misleading listing','Prohibited or unsafe item','Fake photos or incorrect details','Spam or duplicate listing','Other']
      : ['Suspected scam or fraud','Harassment or abusive behaviour','Impersonation or fake identity','Spam or suspicious account','Other'];
    final submitted = await showDialog<bool>(context: context, builder: (ctx) => StatefulBuilder(builder: (ctx, setDialog) => AlertDialog(
      title: Text(targetType == 'listing' ? 'Report this listing' : 'Report this account'),
      content: Form(key: form, child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
        DropdownButtonFormField<String>(
          value: reason, isExpanded: true, decoration: const InputDecoration(labelText: 'Reason'),
          items: reasons.map((r) => DropdownMenuItem(value: r, child: Text(r))).toList(),
          onChanged: (v) => setDialog(() => reason = v ?? reasons.first),
        ),
        const SizedBox(height: 10),
        TextFormField(controller: details, maxLines: 4, maxLength: 2000, decoration: const InputDecoration(labelText: 'Additional details (optional)')),
      ]))),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
        FilledButton(onPressed: () async {
          try {
            await db.from('marketplace_reports').insert({
              'reporter_id': user.id, 'target_type': targetType,
              'product_id': targetType == 'listing' ? productId : null,
              'reported_user_id': targetType == 'account' ? reportedUserId : null,
              'reason': reason, 'details': details.text.trim(),
            });
            if (ctx.mounted) Navigator.pop(ctx, true);
          } catch (_) {
            if (ctx.mounted) ScaffoldMessenger.of(ctx).showSnackBar(const SnackBar(content: Text('Report could not be submitted. Please try again.')));
          }
        }, child: const Text('Submit report')),
      ],
    )));
    details.dispose();
    if (submitted == true && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Thank you. Your report has been sent to the SokoLink safety team.')));
    }
    return submitted == true;
  }
}

