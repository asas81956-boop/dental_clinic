import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class WhatsAppSettingsScreen extends StatefulWidget {
  @override
  _WhatsAppSettingsScreenState createState() => _WhatsAppSettingsScreenState();
}

class _WhatsAppSettingsScreenState extends State<WhatsAppSettingsScreen> {
  final _supabase = Supabase.instance.client;
  final _instanceController = TextEditingController();
  final _tokenController = TextEditingController();
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    final user = _supabase.auth.currentUser;
    if (user == null) return;

    final doctor = await _supabase
        .from('doctors')
        .select('ultra_instance_id, ultra_token')
        .eq('auth_id', user.id)
        .single();

    setState(() {
      _instanceController.text = doctor['ultra_instance_id'] ?? '';
      _tokenController.text = doctor['ultra_token'] ?? '';
    });
  }

  Future<void> _saveSettings() async {
    setState(() => _isLoading = true);

    final user = _supabase.auth.currentUser;
    if (user == null) return;

    await _supabase.from('doctors').update({
      'ultra_instance_id': _instanceController.text.trim(),
      'ultra_token': _tokenController.text.trim(),
    }).eq('auth_id', user.id);

    setState(() => _isLoading = false);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('تم حفظ الإعدادات ✅')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('إعدادات واتساب')),
      body: Padding(
        padding: EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'ربط حساب UltraMsg',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            SizedBox(height: 8),
            Text(
              '1. افتح ultramsg.com وسجل حساب\n'
              '2. اربط رقم واتساب عيادتك (QR Code)\n'
              '3. انسخ Instance ID والToken من Dashboard\n'
              '4. الصقهم هنا',
              style: TextStyle(color: Colors.grey),
            ),
            SizedBox(height: 24),
            TextField(
              controller: _instanceController,
              decoration: InputDecoration(
                labelText: 'Instance ID',
                hintText: 'مثال: instance12345',
                border: OutlineInputBorder(),
              ),
            ),
            SizedBox(height: 16),
            TextField(
              controller: _tokenController,
              decoration: InputDecoration(
                labelText: 'Token',
                hintText: 'الرمز الطويل من UltraMsg',
                border: OutlineInputBorder(),
              ),
              obscureText: true,
            ),
            SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _isLoading ? null : _saveSettings,
                child: _isLoading
                    ? CircularProgressIndicator(color: Colors.white)
                    : Text('حفظ الإعدادات'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
