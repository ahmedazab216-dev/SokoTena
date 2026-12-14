import 'dart:convert';
import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'package:app_links/app_links.dart';
import 'money_formatter.dart';
import 'marketplace_motion.dart';
import 'package:audioplayers/audioplayers.dart';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:video_player/video_player.dart';
import 'package:share_plus/share_plus.dart';
import 'package:cross_file/cross_file.dart';
import 'order_chat_page.dart';
import 'product_chat_page.dart';
import 'seller_inbox_page.dart';
import 'seller_rating_page.dart';
import 'marketplace_growth_pages.dart';
import 'marketplace_report_dialog.dart';

const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
const supabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');
bool supabaseReady = false;
final GlobalKey<NavigatorState> appNavigatorKey = GlobalKey<NavigatorState>();
String? pendingProductDeepLink;
const fcmEnabled = bool.fromEnvironment('FCM_ENABLED', defaultValue: false);

@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp();
}
StreamSubscription<Uri>? _authLinkSubscription;
final FlutterLocalNotificationsPlugin _localNotifications = FlutterLocalNotificationsPlugin();
bool _localNotificationsReady = false;

Future<void> _initializeLocalNotifications() async {
  try {
    const androidSettings = AndroidInitializationSettings('@mipmap/ic_launcher');
    await _localNotifications.initialize(
      const InitializationSettings(android: androidSettings),
    );
    final android = _localNotifications.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    await android?.createNotificationChannel(const AndroidNotificationChannel(
      'sokolink_updates', 'SokoLink updates',
      description: 'Order, seller and account updates from SokoLink.',
      importance: Importance.high,
    ));
    await android?.requestNotificationsPermission();
    _localNotificationsReady = true;
  } catch (error) {
    debugPrint('SokoLink notification initialization failed: $error');
  }
}

Future<void> _showDeviceNotification(Map<String, dynamic> row) async {
  if (!_localNotificationsReady) return;
  try {
    final rawId = (row['id'] ?? DateTime.now().microsecondsSinceEpoch).toString();
    final id = rawId.hashCode & 0x7fffffff;
    await _localNotifications.show(
      id,
      (row['title'] ?? 'SokoLink update').toString(),
      (row['body'] ?? 'You have a new update.').toString(),
      const NotificationDetails(android: AndroidNotificationDetails(
        'sokolink_updates', 'SokoLink updates',
        channelDescription: 'Order, seller and account updates from SokoLink.',
        importance: Importance.high,
        priority: Priority.high,
        icon: '@mipmap/ic_launcher',
      )),
      payload: row['id']?.toString(),
    );
  } catch (error) {
    debugPrint('SokoLink device notification failed: $error');
  }
}

Future<void> _handleAuthLink(Uri uri) async {
  if (!supabaseReady || uri.scheme != 'sokolink') return;
  if (uri.host == 'login-callback') {
    try {
      await Supabase.instance.client.auth.getSessionFromUrl(uri);
    } catch (error) {
      debugPrint('SokoLink email confirmation callback failed: $error');
    }
    return;
  }
  if (uri.host == 'product' && uri.pathSegments.isNotEmpty) {
    final productId = uri.pathSegments.first.trim();
    if (productId.isEmpty) return;
    pendingProductDeepLink = productId;
    final navigator = appNavigatorKey.currentState;
    if (navigator != null) {
      pendingProductDeepLink = null;
      navigator.push(MaterialPageRoute<void>(builder: (_) => SharedProductPage(productId: productId)));
    }
  }
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await _initializeLocalNotifications();
  if (fcmEnabled && Platform.isAndroid) {
    try {
      await Firebase.initializeApp();
      FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);
      FirebaseMessaging.onMessage.listen((message) {
        _showDeviceNotification({
          'id': message.data['notification_id'] ?? message.messageId,
          'title': message.notification?.title ?? 'SokoLink update',
          'body': message.notification?.body ?? 'You have a new update.',
        });
      });
    } catch (error) {
      debugPrint('SokoLink Firebase initialization failed: $error');
    }
  }
  if (supabaseUrl.isNotEmpty && supabaseAnonKey.isNotEmpty) {
    await Supabase.initialize(url: supabaseUrl, anonKey: supabaseAnonKey);
    supabaseReady = true;
    final appLinks = AppLinks();
    _authLinkSubscription = appLinks.uriLinkStream.listen(_handleAuthLink);
    final initialLink = await appLinks.getInitialLink();
    if (initialLink != null) await _handleAuthLink(initialLink);
  }
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.manual, overlays: SystemUiOverlay.values);
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.dark,
    systemNavigationBarColor: Colors.white,
    systemNavigationBarIconBrightness: Brightness.dark,
    systemNavigationBarDividerColor: Colors.white,
  ));
  runApp(const SokoLinkApp());
}

const ink = Color(0xFF102544);
const green = Color(0xFF1769E0); // SokoLink primary cobalt blue
const flagBlue = Color(0xFF0EA5E9); // bright blue accent
const flagYellow = Color(0xFFF2C66D); // restrained champagne accent
const gold = Color(0xFFD6AD62);
const cream = Color(0xFFF4F7FC);

class ThousandsSeparatorInputFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final digits=newValue.text.replaceAll(RegExp(r'[^0-9]'),'');
    if(digits.isEmpty) return const TextEditingValue(text:'');
    final formatted=digits.replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'),(m)=>',');
    return TextEditingValue(text:formatted,selection:TextSelection.collapsed(offset:formatted.length));
  }
}

class TanzaniaFlagBackgroundPainter extends CustomPainter {
  final int style;
  const TanzaniaFlagBackgroundPainter(this.style);

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final colors = switch (style) {
      0 => const [Color(0xFFEAF2FF), Color(0xFFF7FAFF), Color(0xFFE8F4FF)],
      1 => const [Color(0xFFE9F8F1), Color(0xFFEAF3FF), Color(0xFFF7FBFF)],
      _ => const [Color(0xFFF5F8FF), Color(0xFFE5F0FF), Color(0xFFFDFEFF)],
    };
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: colors,
        ).createShader(rect),
    );

    if (style == 0) {
      // A subtle Tanzania-inspired diagonal ribbon, with blue kept dominant.
      final ribbon = Path()
        ..moveTo(size.width * .72, 0)
        ..lineTo(size.width, 0)
        ..lineTo(size.width, size.height * .17)
        ..lineTo(size.width * .80, size.height * .25)
        ..close();
      canvas.drawPath(ribbon, Paint()..color = const Color(0xFF1769E0).withOpacity(.10));
      final goldRibbon = Path()
        ..moveTo(size.width * .78, 0)
        ..lineTo(size.width * .84, 0)
        ..lineTo(size.width * .91, size.height * .20)
        ..lineTo(size.width * .86, size.height * .22)
        ..close();
      canvas.drawPath(goldRibbon, Paint()..color = const Color(0xFFF2C66D).withOpacity(.22));
    } else if (style == 1) {
      canvas.drawCircle(
        Offset(size.width * .96, size.height * .10),
        size.width * .43,
        Paint()..color = const Color(0xFF16A36A).withOpacity(.09),
      );
      canvas.drawCircle(
        Offset(size.width * .04, size.height * .86),
        size.width * .40,
        Paint()..color = const Color(0xFF1769E0).withOpacity(.09),
      );
    } else {
      canvas.drawCircle(
        Offset(size.width * .98, size.height * .08),
        size.width * .46,
        Paint()..color = const Color(0xFF1769E0).withOpacity(.08),
      );
      canvas.drawCircle(
        Offset(size.width * .02, size.height * .90),
        size.width * .38,
        Paint()..color = const Color(0xFF0EA5E9).withOpacity(.07),
      );
      canvas.drawCircle(
        Offset(size.width * .78, size.height * .58),
        size.width * .16,
        Paint()..color = Colors.white.withOpacity(.38),
      );
    }
  }

  @override
  bool shouldRepaint(covariant TanzaniaFlagBackgroundPainter oldDelegate) =>
      oldDelegate.style != style;
}
class SokoLinkApp extends StatelessWidget {
  const SokoLinkApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'SokoLink',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      useMaterial3: true,
      scaffoldBackgroundColor: cream,
      colorScheme: ColorScheme.fromSeed(seedColor: green, brightness: Brightness.light).copyWith(
        primary: green,
        secondary: flagBlue,
        surface: Colors.white,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        foregroundColor: ink,
        elevation: 0,
        centerTitle: false,
      ),
      cardTheme: CardThemeData(
        color: Colors.white,
        elevation: 2,
        shadowColor: Color(0x14102544),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(20))),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
        border: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(16)), borderSide: BorderSide.none),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(16)), borderSide: BorderSide(color: Color(0xFFE4EAF3))),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(16)), borderSide: BorderSide(color: green, width: 1.5)),
      ),
    ),
    navigatorKey: appNavigatorKey,
    home: pendingProductDeepLink == null ? const SokoLinkSplashGate() : SharedProductPage(productId: pendingProductDeepLink!),
  );
}

class SokoLinkLogo extends StatelessWidget {
  final double size;
  const SokoLinkLogo({super.key, this.size = 72});

  @override
  Widget build(BuildContext context) => SvgPicture.asset(
    'assets/branding/sokolink_logo.svg',
    width: size,
    height: size,
    fit: BoxFit.contain,
    semanticsLabel: 'SokoLink official logo',
  );
}

class SokoLinkSplashGate extends StatefulWidget {
  const SokoLinkSplashGate({super.key});
  @override
  State<SokoLinkSplashGate> createState() => _SokoLinkSplashGateState();
}

class _SokoLinkSplashGateState extends State<SokoLinkSplashGate>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  final AudioPlayer _coinPlayer = AudioPlayer();
  bool showHome = false;
  bool soundEnabled = true;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3400),
    )..forward();
    _loadSoundPreference();
    Future.delayed(const Duration(milliseconds: 2040), _playCoinSound);
    Future.delayed(const Duration(milliseconds: 3400), () {
      if (mounted) setState(() => showHome = true);
    });
  }

  Future<void> _loadSoundPreference() async {
    final prefs = await SharedPreferences.getInstance();
    if (mounted) setState(() {
      soundEnabled = prefs.getBool('sokolink_coin_sound_enabled') ?? true;
    });
  }

  Future<void> _playCoinSound() async {
    if (!mounted || !soundEnabled) return;
    try {
      await _coinPlayer.play(BytesSource(_buildCoinWave()));
    } catch (error) {
      debugPrint('SokoLink coin sound unavailable: $error');
    }
  }

  Future<void> _toggleSound() async {
    setState(() => soundEnabled = !soundEnabled);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('sokolink_coin_sound_enabled', soundEnabled);
    if (!soundEnabled) await _coinPlayer.stop();
  }

  Uint8List _buildCoinWave() {
    // A tiny synthesized metallic strike and short rolling shimmer.
    const sampleRate = 8000;
    const duration = 0.78;
    final count = (sampleRate * duration).round();
    final pcm = Int16List(count);
    for (var i = 0; i < count; i++) {
      final t = i / sampleRate;
      var sample = 0.0;
      const tones = <List<double>>[
        [170, .72, 22], [440, .48, 14], [920, .62, 7],
        [1710, .42, 5], [2750, .20, 8], [3850, .08, 10],
      ];
      for (final tone in tones) {
        sample += tone[1] * math.sin(2 * math.pi * tone[0] * t) *
            math.exp(-tone[2] * t);
      }
      if (t > .12) {
        sample += .13 *
            math.sin(2 * math.pi * (1150 + 260 * math.sin(2 * math.pi * 4 * t)) * t) *
            math.pow(math.sin(2 * math.pi * 9 * t), 2).toDouble() *
            math.exp(-4 * (t - .12)).toDouble();
      }
      for (final hit in const <List<double>>[[0, .72], [.16, .20], [.32, .09]]) {
        final click = math.exp(-math.pow((t - hit[0]) / .009, 2).toDouble());
        sample += hit[1] * click * math.sin(2 * math.pi * (3200 - hit[0] * 900) * t);
      }
      final fade = math.min(1.0, math.max(0.0, (duration - t) / .07)).toDouble();
      pcm[i] = (sample * fade * 10500).round().clamp(-32768, 32767).toInt();
    }

    final bytes = ByteData(44 + count * 2);
    void ascii(int offset, String value) {
      for (var i = 0; i < value.length; i++) {
        bytes.setUint8(offset + i, value.codeUnitAt(i));
      }
    }
    ascii(0, 'RIFF');
    bytes.setUint32(4, 36 + count * 2, Endian.little);
    ascii(8, 'WAVE');
    ascii(12, 'fmt ');
    bytes.setUint32(16, 16, Endian.little);
    bytes.setUint16(20, 1, Endian.little);
    bytes.setUint16(22, 1, Endian.little);
    bytes.setUint32(24, sampleRate, Endian.little);
    bytes.setUint32(28, sampleRate * 2, Endian.little);
    bytes.setUint16(32, 2, Endian.little);
    bytes.setUint16(34, 16, Endian.little);
    ascii(36, 'data');
    bytes.setUint32(40, count * 2, Endian.little);
    for (var i = 0; i < count; i++) {
      bytes.setInt16(44 + i * 2, pcm[i], Endian.little);
    }
    return bytes.buffer.asUint8List();
  }

  @override
  void dispose() {
    _controller.dispose();
    _coinPlayer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (showHome) return const HomePage();
    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF071B38), Color(0xFF123D72), Color(0xFF071B38)],
              ),
            ),
          ),
          AnimatedBuilder(
            animation: _controller,
            builder: (context, child) => CustomPaint(
              painter: SokoCoinIntroPainter(_controller.value),
            ),
          ),
          Positioned(
            top: MediaQuery.of(context).padding.top + 12,
            right: 16,
            child: IconButton(
              tooltip: soundEnabled ? 'Mute intro sound' : 'Enable intro sound',
              onPressed: _toggleSound,
              icon: Icon(
                soundEnabled ? Icons.volume_up_rounded : Icons.volume_off_rounded,
                color: Colors.white70,
              ),
            ),
          ),
          Center(
            child: AnimatedBuilder(
              animation: _controller,
              builder: (context, child) {
                final opacity = ((_controller.value - .62) / .25).clamp(0.0, 1.0).toDouble();
                return Opacity(
                  opacity: opacity,
                  child: Transform.scale(
                    scale: .88 + .12 * opacity,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const SokoLinkLogo(size: 154),
                        const SizedBox(height: 12),
                        const Text(
                          'SokoLink',
                          style: TextStyle(
                            fontSize: 30,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 1.2,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 7),
                        const Text(
                          'Your market. Your choice.',
                          style: TextStyle(color: Colors.white70, fontSize: 13),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class SokoCoinIntroPainter extends CustomPainter {
  final double progress;
  SokoCoinIntroPainter(this.progress);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final groundY = h * .79;

    canvas.drawOval(
      Rect.fromCenter(center: Offset(w * .56, groundY + 13), width: w * .62, height: 24),
      Paint()..color = const Color(0xFF77B8FF).withOpacity(.16),
    );

    final phone = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(w * .5, h * .73), width: w * .23, height: h * .24),
      const Radius.circular(22),
    );
    canvas.drawRRect(phone, Paint()..color = const Color(0xFF061225));
    canvas.drawRRect(phone.deflate(4), Paint()..color = const Color(0xFF1C5B91));
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * .5 - 5, h * .625, 10, 3),
        const Radius.circular(3),
      ),
      Paint()..color = Colors.white54,
    );

    double x;
    double y;
    double angle;
    double radius;
    if (progress < .34) {
      final p = progress / .34;
      x = w * (.5 + .30 * p);
      y = h * (.68 - .43 * math.sin(math.pi * p * .82));
      angle = p * math.pi * 5.2;
      radius = 21 + 6 * p;
    } else if (progress < .60) {
      final p = (progress - .34) / .26;
      x = w * (.80 - .22 * p);
      y = h * (.26 + .53 * p * p);
      angle = math.pi * 5.2 + p * math.pi * 3.0;
      radius = 27 + 5 * p;
    } else if (progress < .69) {
      final p = (progress - .60) / .09;
      x = w * .58;
      y = groundY - h * .075 * math.sin(math.pi * p);
      angle = math.pi * 8.2 + p * math.pi * 2.2;
      radius = 31 - 2 * p;
    } else if (progress < .80) {
      final p = (progress - .69) / .11;
      x = w * (.58 - .09 * p);
      y = groundY - 7;
      angle = math.pi * 10.4 + p * math.pi * 5.0;
      radius = 29;
    } else {
      final p = ((progress - .80) / .20).clamp(0.0, 1.0).toDouble();
      x = w * (.49 + .01 * p);
      y = groundY - h * (.05 + .30 * p);
      angle = math.pi * 15.4 + p * math.pi * 1.2;
      radius = 29 + math.max(w, h) * .31 * p * p;
    }

    final zoomStarted = progress >= .80;
    _drawCoin(canvas, Offset(x, y), radius, angle, zoom: zoomStarted);
    if (progress > .91) {
      final impact = ((progress - .91) / .09).clamp(0.0, 1.0).toDouble();
      _drawScreenCracks(canvas, size, Offset(w * .5, h * .43), impact);
    }
  }

  void _drawScreenCracks(Canvas canvas, Size size, Offset center, double intensity) {
    final radius = math.max(size.width, size.height).toDouble();
    final flashRect = Rect.fromCircle(center: center, radius: radius * .30);
    canvas.drawCircle(
      center,
      radius * (.08 + .10 * intensity),
      Paint()
        ..shader = RadialGradient(
          colors: [
            Colors.white.withOpacity(.58 * intensity),
            const Color(0xFFBDE8FF).withOpacity(.24 * intensity),
            Colors.transparent,
          ],
        ).createShader(flashRect),
    );

    canvas.save();
    canvas.clipRect(Offset.zero & size);
    for (var i = 0; i < 12; i++) {
      final angle = (math.pi * 2 * i / 12) + .08 * math.sin(i * 2.3);
      final ux = math.cos(angle);
      final uy = math.sin(angle);
      final px = -uy;
      final py = ux;
      final length = radius * (.22 + .13 * ((i % 4) / 3)) * intensity;
      final path = Path()..moveTo(center.dx, center.dy);
      path.lineTo(center.dx + ux * length * .20 + px * 5, center.dy + uy * length * .20 + py * 5);
      path.lineTo(center.dx + ux * length * .43 - px * 4, center.dy + uy * length * .43 - py * 4);
      path.lineTo(center.dx + ux * length * .68 + px * 3, center.dy + uy * length * .68 + py * 3);
      path.lineTo(center.dx + ux * length, center.dy + uy * length);
      canvas.drawPath(
        path,
        Paint()
          ..color = const Color(0xFF071B38).withOpacity(.76 * intensity)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.6
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
      canvas.drawPath(
        path,
        Paint()
          ..color = Colors.white.withOpacity(.94 * intensity)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.1
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );

      final branch = Path()
        ..moveTo(center.dx + ux * length * .48, center.dy + uy * length * .48)
        ..lineTo(center.dx + ux * length * .57 + px * 12, center.dy + uy * length * .57 + py * 12)
        ..lineTo(center.dx + ux * length * .76 + px * 15, center.dy + uy * length * .76 + py * 15);
      canvas.drawPath(
        branch,
        Paint()
          ..color = Colors.white.withOpacity(.82 * intensity)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.0
          ..strokeCap = StrokeCap.round,
      );
    }
    canvas.restore();
  }

  void _drawCoin(Canvas canvas, Offset center, double radius, double angle, {bool zoom = false}) {
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(angle);
    final coinRect = Rect.fromCenter(center: Offset.zero, width: radius * 2, height: radius * 1.72);
    if (zoom) {
      canvas.drawOval(
        coinRect.inflate(radius * .16).shift(const Offset(0, 9)),
        Paint()..color = const Color(0xFFBDE8FF).withOpacity(.20),
      );
    }
    canvas.drawOval(
      coinRect.shift(const Offset(2, 4)),
      Paint()..color = Colors.black.withOpacity(.42),
    );
    canvas.drawOval(
      coinRect,
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFFFFF0A8), Color(0xFFD69A28), Color(0xFFFFD86A), Color(0xFF9D6715)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ).createShader(coinRect),
    );
    canvas.drawOval(
      coinRect.deflate(math.max(2, radius * .10).toDouble()),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1.5, radius * .055).toDouble()
        ..color = const Color(0xFFFFF0B8),
    );
    final mark = TextPainter(
      text: TextSpan(
        text: 'S',
        style: TextStyle(
          color: const Color(0xFF7A4A08),
          fontSize: math.max(20, radius * .60).toDouble(),
          fontWeight: FontWeight.w900,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    mark.paint(canvas, Offset(-mark.width / 2, -mark.height / 2));
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant SokoCoinIntroPainter oldDelegate) =>
      oldDelegate.progress != progress;
}
class ProductVideoPlayer extends StatefulWidget {
  final String url;
  const ProductVideoPlayer({super.key,required this.url});
  @override State<ProductVideoPlayer> createState()=>_ProductVideoPlayerState();
}
class _ProductVideoPlayerState extends State<ProductVideoPlayer> {
  late final VideoPlayerController controller;
  @override void initState(){super.initState();controller=VideoPlayerController.networkUrl(Uri.parse(widget.url))..initialize().then((_){if(mounted)setState((){});});}
  @override void dispose(){controller.dispose();super.dispose();}
  @override Widget build(BuildContext context)=>Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
    const Text('Seller video',style:TextStyle(fontWeight:FontWeight.bold,color:ink)),const SizedBox(height:8),
    if(!controller.value.isInitialized) const SizedBox(height:160,child:Center(child:CircularProgressIndicator()))
    else AspectRatio(aspectRatio:controller.value.aspectRatio,child:Stack(alignment:Alignment.center,children:[VideoPlayer(controller),IconButton(onPressed:(){setState(()=>controller.value.isPlaying?controller.pause():controller.play());},icon:Icon(controller.value.isPlaying?Icons.pause_circle:Icons.play_circle,color:Colors.white,size:58))]))
  ]);
}

class Product {
  final String id, name, category, emoji, price, location, description;
  final String? imagePath, imageUrl, videoUrl, condition;
  final List<String> imagePaths, imageUrls;
  const Product(this.id, this.name, this.category, this.emoji, this.price, this.location, this.description, {this.imagePath,this.imageUrl,this.videoUrl,this.condition,this.imagePaths=const [],this.imageUrls=const []});
  Map<String,dynamic> toJson() => {'id':id,'name':name,'category':category,'emoji':emoji,'price':price,'location':location,'description':description,'imagePath':imagePath,'imageUrl':imageUrl,'videoUrl':videoUrl,'condition':condition,'imagePaths':imagePaths,'imageUrls':imageUrls};
  factory Product.fromJson(Map<String,dynamic> j) => Product(j['id'],j['name'],j['category'],j['emoji'],j['price'],j['location'],j['description'],imagePath:j['imagePath'],imageUrl:j['imageUrl'],videoUrl:j['videoUrl'],condition:j['condition'],imagePaths:List<String>.from(j['imagePaths'] ?? (j['imagePath']==null?[]:[j['imagePath']])),imageUrls:List<String>.from(j['imageUrls'] ?? (j['imageUrl']==null?[]:[j['imageUrl']])));
}

const products = [
  Product('p1','Fresh Tomatoes','Groceries','🍅','2,500','Kariakoo','Fresh local tomatoes, sold by the selected market vendor.'),
  Product('p2','Organic Bananas','Groceries','🍌','3,000','Mbezi','Fresh bananas sourced from local sellers.'),
  Product('p3','Wireless Earbuds','Electronics','🎧','25,000','Posta','Wireless earbuds for everyday listening.'),
  Product('p4','Everyday Backpack','Fashion','🎒','18,000','Mwenge','A practical backpack for work, school and travel.'),
  Product('p5','Kitchen Blender','Home','🥤','45,000','Sinza','A useful blender for everyday kitchen needs.'),
  Product('p6','Fresh Avocados','Groceries','🥑','1,500','Kinyerezi','Fresh avocados from a local seller.'),
];

class LocalOrder {
  final String number, customer, phone, address, items, total;
  final List<String> imagePaths;
  final bool online;
  final String? id;
  final String status;
  final Map<String, dynamic>? details;
  LocalOrder(this.number,this.customer,this.phone,this.address,this.items,this.total,this.imagePaths,{this.online=false,this.id,this.status='pending',this.details});
}

class NotificationDetailsPage extends StatelessWidget {
  final Map<String, dynamic> notification; final VoidCallback onOpenRelated; final String Function(String) translate;
  const NotificationDetailsPage({super.key, required this.notification, required this.onOpenRelated, required this.translate});
  @override Widget build(BuildContext context) {
    final created=DateTime.tryParse((notification['created_at']??'').toString())?.toLocal();
    final data=notification['data'] is Map?Map<String,dynamic>.from(notification['data'] as Map):<String,dynamic>{};
    final hasOrder=(data['order_id']??data['orderId'])!=null, hasProduct=(data['product_id']??data['productId'])!=null;
    return Scaffold(appBar:AppBar(title:Text(translate('Notification details'))),body:ListView(padding:const EdgeInsets.all(18),children:[
      const CircleAvatar(radius:30,backgroundColor:Color(0xFFEAF2FF),child:Icon(Icons.notifications_active_outlined,color:green,size:30)),
      const SizedBox(height:18),
      Text((notification['title']??'SokoLink update').toString(),style:const TextStyle(fontSize:22,fontWeight:FontWeight.w900,color:ink)),
      const SizedBox(height:12),Text((notification['body']??'No additional message.').toString(),style:const TextStyle(fontSize:16,height:1.5)),
      const SizedBox(height:18),
      _row(translate('Notification type'),(notification['notification_type']??'Update').toString()),
      _row(translate('Received'),created?.toString().substring(0,16)??translate('Time unavailable')),
      ...data.entries.where((e)=>!e.key.toLowerCase().contains('phone')&&!e.key.toLowerCase().contains('email')).map((e)=>_row(e.key.replaceAll('_',' '),e.value.toString())),
      if(hasOrder||hasProduct) ...[const SizedBox(height:18),FilledButton.icon(onPressed:onOpenRelated,icon:const Icon(Icons.open_in_new),label:Text(hasOrder?translate('Open related order'):translate('Open related product')))],
    ]));
  }
  Widget _row(String a,String b)=>ListTile(contentPadding:EdgeInsets.zero,title:Text(a,style:const TextStyle(fontSize:12,color:Colors.black54)),subtitle:Text(b,style:const TextStyle(fontWeight:FontWeight.w700,color:ink)));
}
class OrderDetailsPage extends StatelessWidget {
  final Map<String,dynamic> order; final String Function(String) translate; const OrderDetailsPage({super.key,required this.order,required this.translate});
  @override Widget build(BuildContext context) {
    final items=order['order_items'] as List? ?? const [], created=DateTime.tryParse((order['created_at']??'').toString())?.toLocal();
    final status=(order['status']??'pending').toString();
    final canChat=order['id']!=null&&const ['confirmed','preparing','out_for_delivery','completed'].contains(status);
    String amount(dynamic v) => formatTzs(v);
    return Scaffold(appBar:AppBar(title:Text(translate('Order details'))),body:ListView(padding:const EdgeInsets.all(18),children:[
      Text('Order #${order['order_number']??order['id']??''}',style:const TextStyle(fontSize:21,fontWeight:FontWeight.w900,color:ink)),
      const SizedBox(height:8),Chip(label:Text(status.replaceAll('_',' ').toUpperCase())),
      _row(Icons.calendar_today_outlined,translate('Order date'),created?.toString().substring(0,16)??'Not available'),
      _row(Icons.person_outline,translate('Customer'),(order['customer_name']??'Not available').toString()),
      _row(Icons.phone_outlined,translate('Contact'),(order['customer_phone']??'Not available').toString()),
      _row(Icons.location_on_outlined,translate('Delivery address'),(order['delivery_address']??'Not available').toString()),
      if((order['delivery_notes']??'').toString().isNotEmpty)_row(Icons.notes,translate('Delivery notes'),order['delivery_notes'].toString()),
      const SizedBox(height:18),Text(translate('Items in this order'),style:const TextStyle(fontSize:18,fontWeight:FontWeight.w900,color:ink)),
      if(items.isEmpty)Text(translate('Item details are not available.')) else ...items.map((raw){
        final item=Map<String,dynamic>.from(raw as Map), product=item['products'] is Map?Map<String,dynamic>.from(item['products']):<String,dynamic>{}, seller=item['seller'] is Map?Map<String,dynamic>.from(item['seller']):<String,dynamic>{};
        final images=(product['image_urls'] as List? ?? const []).map((e)=>e.toString()).toList(); if(images.isEmpty&&product['image_url']!=null)images.add(product['image_url'].toString());
        return Card(child:Padding(padding:const EdgeInsets.all(14),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          Text((item['product_name']??product['name']??'Product').toString(),style:const TextStyle(fontWeight:FontWeight.w900,color:ink,fontSize:16)),
          if(images.isNotEmpty)SizedBox(height:130,child:ListView(scrollDirection:Axis.horizontal,children:images.map((url)=>Padding(padding:const EdgeInsets.only(right:8),child:ClipRRect(borderRadius:BorderRadius.circular(10),child:Image.network(url,width:130,fit:BoxFit.cover,errorBuilder:(_,__,___)=>const SizedBox(width:130,child:Icon(Icons.image_not_supported)))))).toList())),
          if((product['description']??'').toString().isNotEmpty)Text(product['description'].toString()),
          _row(Icons.storefront_outlined,translate('Seller'),(seller['full_name']??translate('Seller')).toString()),_row(Icons.inventory_2_outlined,translate('Quantity'),(item['quantity']??1).toString()),
          _row(Icons.sell_outlined,translate('Unit price'),amount(item['unit_price_tzs'])),_row(Icons.calculate_outlined,translate('Line total'),amount(item['line_total_tzs'])),
        ])));
      }),
      const Divider(height:28),_row(Icons.shopping_basket_outlined,translate('Subtotal'),amount(order['subtotal_tzs'])),_row(Icons.local_shipping_outlined,translate('Delivery fee'),amount(order['delivery_fee_tzs'])),
      _row(Icons.payments_outlined,translate('Total'),amount(order['total_tzs'])),_row(Icons.payment_outlined,translate('Payment method'),(order['payment_method']??'cash_on_delivery').toString().replaceAll('_',' ')),
      _row(Icons.verified_outlined,translate('Payment status'),(order['payment_status']??'pending').toString().replaceAll('_',' ')),
      if((order['payment_reference']??'').toString().isNotEmpty)_row(Icons.receipt_outlined,translate('Payment reference'),order['payment_reference'].toString()),
      if(canChat)FilledButton.icon(onPressed:()=>Navigator.of(context).push(MaterialPageRoute<void>(builder:(_)=>OrderChatPage(orderId:order['id'].toString(),orderNumber:(order['order_number']??'').toString()))),icon:const Icon(Icons.chat_bubble_outline),label:Text(translate('Chat about this order'))),
    ]));
  }
  Widget _row(IconData icon,String label,String value)=>ListTile(contentPadding:EdgeInsets.zero,leading:Icon(icon,color:green),title:Text(label,style:const TextStyle(fontSize:12,color:Colors.black54)),subtitle:Text(value,style:const TextStyle(fontWeight:FontWeight.w700,color:ink)));
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int tab = 0, category = 0, backgroundStyle = 0;
  String appLanguage = 'en';
  String countryCode = 'TZ';
  String search = '';
  final Map<String,int> cart = {};
  final Set<String> saved = {};
  final List<LocalOrder> orders = [];
  List<Product> myProducts = [...products];
  bool productsLoaded = false;
  int productsOffset = 0;
  bool hasMoreProducts = true;
  bool loadingMoreProducts = false;
  Future<String>? _roleFuture;
  bool _isSigningOut = false;
  int _unreadNotifications = 0;
  RealtimeChannel? _notificationChannel;
  StreamSubscription<AuthState>? _notificationAuthSubscription;
  StreamSubscription<String>? _fcmTokenSubscription;
  StreamSubscription<RemoteMessage>? _fcmOpenedSubscription;

  Future<void> _registerFcmToken() async {
    if (!fcmEnabled || !supabaseReady || !Platform.isAndroid) return;
    final client = Supabase.instance.client;
    final user = client.auth.currentUser;
    if (user == null) return;
    try {
      await FirebaseMessaging.instance.requestPermission(alert: true, badge: true, sound: true);
      final token = await FirebaseMessaging.instance.getToken();
      if (token != null && token.isNotEmpty) {
        await client.rpc('register_push_device_token', params: {'p_fcm_token': token});
      }
    } catch (error) {
      debugPrint('SokoLink FCM token registration failed: $error');
    }
  }

  Future<void> _removeFcmToken() async {
    if (!fcmEnabled || !supabaseReady || !Platform.isAndroid) return;
    final client = Supabase.instance.client;
    final user = client.auth.currentUser;
    if (user == null) return;
    try {
      final token = await FirebaseMessaging.instance.getToken();
      if (token != null) {
        await client.rpc('unregister_push_device_token', params: {'p_fcm_token': token});
      }
    } catch (error) {
      debugPrint('SokoLink FCM token cleanup failed: $error');
    }
  }

  Future<void> _configureNotificationListener() async {
    if (!supabaseReady) return;
    await _registerFcmToken();
    final client = Supabase.instance.client;
    final oldChannel = _notificationChannel;
    _notificationChannel = null;
    if (oldChannel != null) {
      try { await client.removeChannel(oldChannel); } catch (_) {}
    }
    final user = client.auth.currentUser;
    if (user == null) {
      if (mounted) setState(() => _unreadNotifications = 0);
      return;
    }
    try {
      final existing = await client.from('user_notifications')
          .select('id').eq('recipient_id', user.id).isFilter('read_at', null);
      if (mounted) setState(() => _unreadNotifications = (existing as List).length);
    } catch (error) {
      debugPrint('SokoLink notification inbox is not ready yet: $error');
    }
    _notificationChannel = client.channel('sokolink-notifications-${user.id}')
      ..onPostgresChanges(
        event: PostgresChangeEvent.insert,
        schema: 'public',
        table: 'user_notifications',
        filter: PostgresChangeFilter(
          type: PostgresChangeFilterType.eq,
          column: 'recipient_id',
          value: user.id,
        ),
        callback: (payload) {
          final row = Map<String, dynamic>.from(payload.newRecord);
          _showDeviceNotification(row);
          if (mounted) setState(() => _unreadNotifications++);
        },
      )
      ..subscribe();
  }

  Future<void> _openNotificationTarget(Map<String, dynamic> notification) async {
    final rawData = notification['data'];
    final data = rawData is Map ? Map<String, dynamic>.from(rawData) : <String, dynamic>{};
    final orderId = (data['order_id'] ?? data['orderId'])?.toString();
    if (orderId != null && orderId.isNotEmpty && supabaseReady) {
      try {
        final row = await Supabase.instance.client.from('orders').select('id,order_number,customer_id,customer_name,customer_phone,delivery_address,delivery_notes,payment_method,payment_status,payment_reference,subtotal_tzs,delivery_fee_tzs,total_tzs,status,created_at,order_items(id,product_id,seller_id,product_name,unit_price_tzs,quantity,line_total_tzs,products(name,category,description,condition,image_url,image_urls,location),seller:profiles!order_items_seller_id_fkey(full_name))').eq('id', orderId).single();
        if (!mounted) return;
        await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => OrderDetailsPage(order: Map<String, dynamic>.from(row), translate: tr)));
        return;
      } catch (error) { debugPrint('SokoLink notification order target unavailable: $error'); }
    }
    final productId = (data['product_id'] ?? data['productId'])?.toString();
    if (productId != null && productId.isNotEmpty && mounted) {
      final matches = myProducts.where((item) => item.id == productId);
      if (matches.isNotEmpty) { _details(matches.first); return; }
      await Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => SharedProductPage(productId: productId),
      ));
      return;
    }
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr('No linked order or product is available for this notification.'))));
  }

  Future<void> _showNotifications() async {
    if (!supabaseReady || Supabase.instance.client.auth.currentUser == null) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr('Sign in to view your notifications.'))),
      );
      return;
    }
    final client = Supabase.instance.client;
    final user = client.auth.currentUser!;
    try {
      final rows = await client.from('user_notifications')
          .select('id,notification_type,title,body,data,created_at,read_at')
          .eq('recipient_id', user.id)
          .order('created_at', ascending: false)
          .limit(60);
      for (final item in rows) {
        if (item['read_at'] == null) {
          await client.from('user_notifications').update({'read_at': DateTime.now().toUtc().toIso8601String()})
              .eq('id', item['id'].toString()).eq('recipient_id', user.id);
        }
      }
      if (!mounted) return;
      setState(() => _unreadNotifications = 0);
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        builder: (sheetContext) => SafeArea(
          child: SizedBox(
            height: MediaQuery.of(sheetContext).size.height * .78,
            child: Column(children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(20, 18, 20, 10),
                child: Row(children: [
                  Icon(Icons.notifications_active_outlined, color: green),
                  SizedBox(width: 10),
                  Text('Notifications', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: ink)),
                ]),
              ),
              const Divider(height: 1),
              Expanded(child: rows.isEmpty
                ? Center(child: Text(tr('No notifications yet.')))
                : ListView.separated(
                    padding: const EdgeInsets.all(14),
                    itemCount: rows.length,
                    separatorBuilder: (_, __) => const Divider(height: 12),
                    itemBuilder: (context, index) {
                      final row = Map<String, dynamic>.from(rows[index]);
                      final created = DateTime.tryParse((row['created_at'] ?? '').toString())?.toLocal();
                      return ListTile(
                        leading: CircleAvatar(
                          backgroundColor: const Color(0xFFEAF2FF),
                          child: Icon(_notificationIcon((row['notification_type'] ?? '').toString()), color: green),
                        ),
                        title: Text((row['title'] ?? 'SokoLink update').toString(), style: const TextStyle(fontWeight: FontWeight.w800)),
                        subtitle: Text('${row['body'] ?? ''}${created == null ? '' : '\\n${created.toString().substring(0, 16)}'}'),
                        isThreeLine: true,
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => NotificationDetailsPage(notification: row, onOpenRelated: () => _openNotificationTarget(row), translate: tr))),
                      );
                    },
                  )),
            ]),
          ),
        ),
      );
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not load notifications. Apply the notifications database migration first. $error')),
      );
    }
  }

  IconData _notificationIcon(String type) => switch (type) {
    'new_order' || 'new_sale' || 'order_created' => Icons.shopping_bag_outlined,
    'new_customer' => Icons.person_add_alt_1_outlined,
    'commission_payable' || 'commission_pending' => Icons.account_balance_wallet_outlined,
    'payment_update' => Icons.payments_outlined,
    'order_status' => Icons.local_shipping_outlined,
    'seller_application' || 'seller_application_update' || 'super_seller_activated' || 'super_seller_rejected' => Icons.workspace_premium,
    'customer_feedback' || 'feedback_update' => Icons.support_agent,
    _ => Icons.notifications_outlined,
  };

  Future<void> _signOut() async {
    if (_isSigningOut || !mounted) return;

    // Render immediate feedback before touching auth or push services.
    setState(() => _isSigningOut = true);
    try {
      // Remove this account's push-token association before clearing its session.
      await _removeFcmToken();
      await Supabase.instance.client.auth.signOut(
        scope: SignOutScope.local,
      );

      if (!mounted) return;
      setState(() {
        _roleFuture = Future<String>.value('customer');
        tab = 4;
        cart.clear();
        saved.clear();
        orders.clear();
        _isSigningOut = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('You have signed out.')),
      );
    } catch (error) {
      if (!mounted) return;
      setState(() => _isSigningOut = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Sign out failed. Please try again: $error')),
      );
    }
  }

  @override
  void initState() {
    super.initState();
    _initializeApp();
    if (supabaseReady) {
      _notificationAuthSubscription = Supabase.instance.client.auth.onAuthStateChange.listen((_) {
        _configureNotificationListener();
      });
      if (fcmEnabled && Platform.isAndroid) {
        try {
          _fcmTokenSubscription = FirebaseMessaging.instance.onTokenRefresh.listen((token) async {
            final client = Supabase.instance.client;
            final user = client.auth.currentUser;
            if (user == null || token.isEmpty) return;
            try {
              await client.rpc('register_push_device_token', params: {'p_fcm_token': token});
            } catch (error) {
              debugPrint('SokoLink refreshed FCM token registration failed: $error');
            }
          });
        } catch (error) {
          debugPrint('SokoLink FCM token refresh listener unavailable: $error');
        }
        _fcmOpenedSubscription = FirebaseMessaging.onMessageOpenedApp.listen(_handleRemoteNotificationTap);
        FirebaseMessaging.instance.getInitialMessage().then((message) {
          if (message != null) _handleRemoteNotificationTap(message);
        });
      }
    }
  }

  Future<void> _handleRemoteNotificationTap(RemoteMessage message) async {
    if (!supabaseReady) return;
    final notificationId = message.data['notification_id']?.toString();
    final user = Supabase.instance.client.auth.currentUser;
    if (notificationId == null || notificationId.isEmpty || user == null) return;
    try {
      final raw = await Supabase.instance.client
          .from('user_notifications')
          .select('id,notification_type,title,body,data,created_at,read_at')
          .eq('id', notificationId)
          .eq('recipient_id', user.id)
          .maybeSingle();
      if (raw == null || !mounted) return;
      final row = Map<String, dynamic>.from(raw);
      await Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => NotificationDetailsPage(
          notification: row,
          onOpenRelated: () => _openNotificationTarget(row),
          translate: tr,
        ),
      ));
    } catch (error) {
      debugPrint('SokoLink push notification tap could not be opened: $error');
    }
  }

  Future<void> _initializeApp() async {
    await _loadPreferences();
    await _loadProducts();
    await _configureNotificationListener();
  }

  @override
  void dispose() {
    _notificationAuthSubscription?.cancel();
    _fcmTokenSubscription?.cancel();
    _fcmOpenedSubscription?.cancel();
    final channel = _notificationChannel;
    if (channel != null && supabaseReady) {
      Supabase.instance.client.removeChannel(channel);
    }
    super.dispose();
  }

  Future<void> _loadPreferences() async {
    final prefs=await SharedPreferences.getInstance();
    if(!mounted)return;
    setState(() { backgroundStyle=prefs.getInt('sokotena_background_style')??0; appLanguage=prefs.getString('sokotena_language')??'en'; countryCode='TZ'; });
  }
  Future<void> _setBackground(int value) async {
    setState(()=>backgroundStyle=value);
    final prefs=await SharedPreferences.getInstance();
    await prefs.setInt('sokotena_background_style',value);
  }
  String get currencyCode => countryCode=='KE' ? 'KES' : 'TZS';
  String get countryName => countryCode=='KE' ? 'Kenya 🇰🇪' : 'Tanzania 🇹🇿';
  String get defaultCity => countryCode=='KE' ? 'Nairobi' : 'Dar es Salaam';

  Future<void> _setLanguage(String value) async {
    setState(()=>appLanguage=value);
    final prefs=await SharedPreferences.getInstance();
    await prefs.setString('sokotena_language',value);
  }
  String tr(String key) {
    const words={
      "Seller commission ledger": {'ar': "سجل عمولات البائع", 'sw': "Daftari la kamisheni za wauzaji", 'fr': "Registre des commissions vendeurs"},
      "Support: customer complaints inbox": {'ar': "الدعم: صندوق شكاوى العملاء", 'sw': "Usaidizi: kikasha cha malalamiko", 'fr': "Assistance : boîte des réclamations clients"},
      "Admin: manage customer reports": {'ar': "الإدارة: إدارة بلاغات العملاء", 'sw': "Msimamizi: simamia taarifa za wateja", 'fr': "Admin : gérer les signalements clients"},
      "Admin: approve seller applications": {'ar': "الإدارة: الموافقة على طلبات البائعين", 'sw': "Msimamizi: idhinisha maombi ya wauzaji", 'fr': "Admin : approuver les demandes des vendeurs"},
      "Admin: manage orders & sales": {'ar': "الإدارة: إدارة الطلبات والمبيعات", 'sw': "Msimamizi: simamia maagizo na mauzo", 'fr': "Admin : gérer les commandes et les ventes"},
      "Owner • Team access": {'ar': "المالك • صلاحيات الفريق", 'sw': "Mmiliki • Ruhusa za timu", 'fr': "Propriétaire • Accès de l’équipe"},
      "Add an existing SokoLink account as an administrator or customer-support agent. The account must already have signed in once.": {'ar': "أضف حسابًا موجودًا في SokoLink كمسؤول أو موظف دعم عملاء. يجب أن يكون الحساب قد سجّل الدخول مرة واحدة على الأقل.", 'sw': "Ongeza akaunti iliyopo ya SokoLink kama msimamizi au msaidizi wa wateja. Akaunti lazima iwe imeingia angalau mara moja.", 'fr': "Ajoutez un compte SokoLink existant comme administrateur ou agent d’assistance. Le compte doit s’être connecté au moins une fois."},
      "Current team": {'ar': "الفريق الحالي", 'sw': "Timu ya sasa", 'fr': "Équipe actuelle"},
      "Team member login email": {'ar': "بريد تسجيل دخول عضو الفريق", 'sw': "Barua pepe ya kuingia ya mwanatimu", 'fr': "E-mail de connexion du membre"},
      "Role": {'ar': "الدور", 'sw': "Jukumu", 'fr': "Rôle"},
      "Remove staff access": {'ar': "إزالة صلاحية الموظف", 'sw': "Ondoa ruhusa za mfanyakazi", 'fr': "Retirer l’accès du personnel"},
      "No staff accounts yet.": {'ar': "لا توجد حسابات موظفين حتى الآن.", 'sw': "Bado hakuna akaunti za wafanyakazi.", 'fr': "Aucun compte du personnel pour le moment."},
      "Save team permissions": {'ar': "حفظ صلاحيات الفريق", 'sw': "Hifadhi ruhusa za timu", 'fr': "Enregistrer les autorisations de l’équipe"},
      "Only the Owner can change staff roles. The Owner role cannot be assigned from this screen.": {'ar': "المالك فقط يمكنه تغيير أدوار الموظفين. لا يمكن تعيين دور المالك من هذه الشاشة.", 'sw': "Mmiliki pekee anaweza kubadilisha majukumu ya wafanyakazi. Jukumu la Mmiliki haliwezi kutolewa kwenye ukurasa huu.", 'fr': "Seul le propriétaire peut modifier les rôles du personnel. Le rôle de propriétaire ne peut pas être attribué depuis cet écran."},
      "Enter a valid account email.": {'ar': "أدخل بريدًا إلكترونيًا صالحًا للحساب.", 'sw': "Weka barua pepe sahihi ya akaunti.", 'fr': "Saisissez une adresse e-mail de compte valide."},
      "Team permissions updated.": {'ar': "تم تحديث صلاحيات الفريق.", 'sw': "Ruhusa za timu zimesasishwa.", 'fr': "Autorisations de l’équipe mises à jour."},
      "Only the company Owner can approve financial collection.": {'ar': "مالك الشركة فقط يمكنه اعتماد التحصيل المالي.", 'sw': "Mmiliki wa kampuni pekee ndiye anayeweza kuidhinisha ukusanyaji wa fedha.", 'fr': "Seul le propriétaire de l’entreprise peut approuver l’encaissement."},
      "Only the company Owner can approve Super Seller payments.": {'ar': "مالك الشركة فقط يمكنه اعتماد مدفوعات Super Seller.", 'sw': "Mmiliki wa kampuni pekee ndiye anayeweza kuidhinisha malipo ya Super Seller.", 'fr': "Seul le propriétaire de l’entreprise peut approuver les paiements Super Seller."},
      "Order could not be submitted:": {'ar': "تعذر إرسال الطلب:", 'sw': "Agizo halikuweza kutumwa:", 'fr': "La commande n’a pas pu être envoyée :"},
      "Please choose your ward / local area.": {'ar': "يرجى اختيار الحارة أو المنطقة المحلية.", 'sw': "Tafadhali chagua kata au eneo lako.", 'fr': "Veuillez choisir votre quartier ou zone locale."},
      "Sign in from Account before placing an online order.": {'ar': "سجّل الدخول من صفحة الحساب قبل تقديم طلب عبر الإنترنت.", 'sw': "Ingia kupitia Akaunti kabla ya kuweka agizo la mtandaoni.", 'fr': "Connectez-vous depuis Compte avant de passer une commande en ligne."},
      "Please choose products published in the online marketplace.": {'ar': "يرجى اختيار منتجات منشورة في السوق الإلكتروني.", 'sw': "Tafadhali chagua bidhaa zilizochapishwa sokoni mtandaoni.", 'fr': "Veuillez choisir des produits publiés sur la marketplace."},
      "Order saved on this phone only. Online service is not active yet.": {'ar': "تم حفظ الطلب على هذا الهاتف فقط. الخدمة عبر الإنترنت غير مفعّلة بعد.", 'sw': "Agizo limehifadhiwa kwenye simu hii pekee. Huduma ya mtandaoni bado haijawashwa.", 'fr': "Commande enregistrée uniquement sur ce téléphone. Le service en ligne n’est pas encore actif."},
      "Your order was submitted. You can follow it in your report history.": {'ar': "تم إرسال طلبك. يمكنك متابعته من سجل البلاغات.", 'sw': "Taarifa yako imetumwa. Unaweza kuifuatilia kwenye historia ya taarifa zako.", 'fr': "Votre signalement a été envoyé. Vous pouvez le suivre dans votre historique."},
      "Could not load history. Apply the feedback database update and try again.": {'ar': "تعذر تحميل السجل. طبّق تحديث قاعدة بيانات الملاحظات ثم حاول مجددًا.", 'sw': "Historia haikuweza kupakiwa. Tekeleza sasisho la hifadhidata ya maoni kisha ujaribu tena.", 'fr': "Impossible de charger l’historique. Appliquez la mise à jour de la base des retours puis réessayez."},
      "Seller applications": {'ar': "طلبات البائعين", 'sw': "Maombi ya wauzaji", 'fr': "Demandes des vendeurs"},
      "SAFETY NOTICE": {'ar': "تنبيه أمان", 'sw': "TAARIFA YA USALAMA", 'fr': "AVIS DE SÉCURITÉ"},
      "Order date": {'ar': "تاريخ الطلب", 'sw': "Tarehe ya agizo", 'fr': "Date de commande"},
      "Customer": {'ar': "العميل", 'sw': "Mteja", 'fr': "Client"},
      "Contact": {'ar': "التواصل", 'sw': "Mawasiliano", 'fr': "Contact"},
      "Delivery address": {'ar': "عنوان التوصيل", 'sw': "Anwani ya usafirishaji", 'fr': "Adresse de livraison"},
      "Delivery notes": {'ar': "ملاحظات التوصيل", 'sw': "Maelezo ya usafirishaji", 'fr': "Notes de livraison"},
      "Seller": {'ar': "البائع", 'sw': "Muuzaji", 'fr': "Vendeur"},
      "Quantity": {'ar': "الكمية", 'sw': "Idadi", 'fr': "Quantité"},
      "Payment status": {'ar': "حالة الدفع", 'sw': "Hali ya malipo", 'fr': "Statut du paiement"},
      "Payment reference": {'ar': "مرجع الدفع", 'sw': "Kumbukumbu ya malipo", 'fr': "Référence de paiement"},
      "Open related order": {'ar': "فتح الطلب المرتبط", 'sw': "Fungua agizo husika", 'fr': "Ouvrir la commande associée"},
      "Open related product": {'ar': "فتح المنتج المرتبط", 'sw': "Fungua bidhaa husika", 'fr': "Ouvrir le produit associé"},
      "Notification type": {'ar': "نوع الإشعار", 'sw': "Aina ya arifa", 'fr': "Type de notification"},
      "Received": {'ar': "تم الاستلام", 'sw': "Imepokelewa", 'fr': "Reçu"},
      "Time unavailable": {'ar': "الوقت غير متاح", 'sw': "Muda haupatikani", 'fr': "Heure indisponible"},
      "Seller commission reconciliation": {'ar': "مطابقة عمولات البائعين", 'sw': "Ulinganishaji wa kamisheni za wauzaji", 'fr': "Rapprochement des commissions vendeurs"},
      "Orders & sales management": {'ar': "إدارة الطلبات والمبيعات", 'sw': "Usimamizi wa maagizo na mauzo", 'fr': "Gestion des commandes et des ventes"},
      "No commission entries yet.": {'ar': "لا توجد سجلات عمولات حتى الآن.", 'sw': "Bado hakuna rekodi za kamisheni.", 'fr': "Aucune commission enregistrée pour le moment."},
      "Record commission collection": {'ar': "تسجيل تحصيل العمولة", 'sw': "Rekodi ukusanyaji wa kamisheni", 'fr': "Enregistrer l’encaissement de la commission"},
      "Receipt / transfer reference": {'ar': "مرجع الإيصال / التحويل", 'sw': "Kumbukumbu ya risiti / uhamisho", 'fr': "Référence du reçu / virement"},
      "Confirm received": {'ar': "تأكيد الاستلام", 'sw': "Thibitisha kupokea", 'fr': "Confirmer la réception"},
      "Mark collected": {'ar': "تحديد كمحصّل", 'sw': "Weka kuwa imekusanywa", 'fr': "Marquer comme encaissé"},
      "Review manual payment": {'ar': "مراجعة الدفع اليدوي", 'sw': "Kagua malipo ya mkono", 'fr': "Vérifier le paiement manuel"},
      "Mark not received": {'ar': "تحديد أنه لم يُستلم", 'sw': "Weka kuwa haijapokelewa", 'fr': "Marquer comme non reçu"},
      "Update order status": {'ar': "تحديث حالة الطلب", 'sw': "Sasisha hali ya agizo", 'fr': "Mettre à jour le statut de la commande"},
      "New status": {'ar': "الحالة الجديدة", 'sw': "Hali mpya", 'fr': "Nouveau statut"},
      "Awaiting payment": {'ar': "بانتظار الدفع", 'sw': "Inasubiri malipo", 'fr': "En attente de paiement"},
      "Pending": {'ar': "معلّق", 'sw': "Inasubiri", 'fr': "En attente"},
      "Confirmed": {'ar': "مؤكد", 'sw': "Imethibitishwa", 'fr': "Confirmé"},
      "Preparing": {'ar': "قيد التجهيز", 'sw': "Inaandaliwa", 'fr': "En préparation"},
      "Out for delivery": {'ar': "خرج للتوصيل", 'sw': "Iko njiani kupelekwa", 'fr': "En cours de livraison"},
      "Completed": {'ar': "مكتمل", 'sw': "Imekamilika", 'fr': "Terminée"},
      "Cancelled": {'ar': "ملغي", 'sw': "Imeghairiwa", 'fr': "Annulée"},
      "Returned": {'ar': "مرتجع", 'sw': "Imerejeshwa", 'fr': "Retournée"},
      "Refunded": {'ar': "تم رد المبلغ", 'sw': "Imerejeshewa fedha", 'fr': "Remboursée"},
      "Save update": {'ar': "حفظ التحديث", 'sw': "Hifadhi sasisho", 'fr': "Enregistrer la mise à jour"},
      "Review reports, update their status, and send a reply to the customer.": {'ar': "راجع البلاغات وحدّث حالتها وأرسل ردًا إلى العميل.", 'sw': "Kagua taarifa, sasisha hali yake na umjibu mteja.", 'fr': "Examinez les signalements, mettez leur statut à jour et répondez au client."},
      "No customer reports yet.": {'ar': "لا توجد بلاغات من العملاء حتى الآن.", 'sw': "Bado hakuna taarifa za wateja.", 'fr': "Aucun signalement client pour le moment."},
      "Previous reply:": {'ar': "الرد السابق:", 'sw': "Jibu la awali:", 'fr': "Réponse précédente :"},
      "Reply to customer": {'ar': "الرد على العميل", 'sw': "Mjibu mteja", 'fr': "Répondre au client"},
      "Under review": {'ar': "قيد المراجعة", 'sw': "Inakaguliwa", 'fr': "En cours d’examen"},
      "In progress": {'ar': "قيد التنفيذ", 'sw': "Inaendelea", 'fr': "En cours"},
      "Resolved": {'ar': "تم الحل", 'sw': "Imetatuliwa", 'fr': "Résolu"},
      "Closed": {'ar': "مغلق", 'sw': "Imefungwa", 'fr': "Fermé"},
      "Approve genuine sellers here. Approval automatically grants seller access.": {'ar': "اعتمد البائعين الحقيقيين هنا. الموافقة تمنحهم صلاحية البيع تلقائيًا.", 'sw': "Idhinisha wauzaji halisi hapa. Idhini huwapa ruhusa ya kuuza moja kwa moja.", 'fr': "Approuvez les vendeurs authentiques ici. L’approbation leur donne automatiquement l’accès vendeur."},
      "No seller applications yet.": {'ar': "لا توجد طلبات بائعين حتى الآن.", 'sw': "Bado hakuna maombi ya wauzaji.", 'fr': "Aucune demande de vendeur pour le moment."},
      "Phone:": {'ar': "الهاتف:", 'sw': "Simu:", 'fr': "Téléphone :"},
      "Area:": {'ar': "المنطقة:", 'sw': "Eneo:", 'fr': "Zone :"},
      "Admin note:": {'ar': "ملاحظة الإدارة:", 'sw': "Dokezo la msimamizi:", 'fr': "Note de l’administration :"},
      "Reject": {'ar': "رفض", 'sw': "Kataa", 'fr': "Rejeter"},
      "Unit price": {'ar': "سعر الوحدة", 'sw': "Bei ya kipande", 'fr': "Prix unitaire"},
      "Line total": {'ar': "إجمالي البند", 'sw': "Jumla ya bidhaa", 'fr': "Total de la ligne"},
      "Delivery fee": {'ar': "رسوم التوصيل", 'sw': "Ada ya usafirishaji", 'fr': "Frais de livraison"},
      "Total": {'ar': "الإجمالي", 'sw': "Jumla", 'fr': "Total"},
      "Seller:": {'ar': "البائع:", 'sw': "Muuzaji:", 'fr': "Vendeur :"},
      "Category:": {'ar': "الفئة:", 'sw': "Aina:", 'fr': "Catégorie :"},
      "Condition:": {'ar': "الحالة:", 'sw': "Hali:", 'fr': "État :"},
      "Not specified": {'ar': "غير محدد", 'sw': "Haijabainishwa", 'fr': "Non précisé"},
      "Safety notice": {'ar': "تنبيه أمان", 'sw': "TAARIFA YA USALAMA", 'fr': "AVIS DE SÉCURITÉ"},
      "Photo": {'ar': "صورة", 'sw': "Picha", 'fr': "Photo"},
      "Video available": {'ar': "الفيديو متاح", 'sw': "Video inapatikana", 'fr': "Vidéo disponible"},
      "Items:": {'ar': "المنتجات:", 'sw': "Bidhaa:", 'fr': "Articles :"},
      "Payment:": {'ar': "الدفع:", 'sw': "Malipo:", 'fr': "Paiement :"},
      "Reference:": {'ar': "المرجع:", 'sw': "Kumbukumbu:", 'fr': "Référence :"},
      "Order:": {'ar': "الطلب:", 'sw': "Agizo:", 'fr': "Commande :"},
      "Status:": {'ar': "الحالة:", 'sw': "Hali:", 'fr': "Statut :"},
      "View my shop": {'ar': "عرض متجري", 'sw': "Tazama duka langu", 'fr': "Voir ma boutique"},
      "View seller details": {'ar': "عرض تفاصيل البائع", 'sw': "Tazama maelezo ya muuzaji", 'fr': "Voir les détails du vendeur"},
      "Open seller message inbox": {'ar': "فتح رسائل البائع", 'sw': "Fungua ujumbe wa muuzaji", 'fr': "Ouvrir la boîte de messages du vendeur"},
      "Payment will be checked manually": {'ar': "سيتم التحقق من الدفع يدويًا", 'sw': "Malipo yatakaguliwa kwa mikono", 'fr': "Le paiement sera vérifié manuellement"},
      "Notification details": {'ar': "تفاصيل الإشعار", 'sw': "Maelezo ya arifa", 'fr': "Détails de la notification"},
      "Order details": {'ar': "تفاصيل الطلب", 'sw': "Maelezo ya agizo", 'fr': "Détails de la commande"},
      "Items in this order": {'ar': "المنتجات في هذا الطلب", 'sw': "Bidhaa katika agizo hili", 'fr': "Articles de cette commande"},
      "Item details are not available.": {'ar': "تفاصيل المنتج غير متاحة.", 'sw': "Maelezo ya bidhaa hayapatikani.", 'fr': "Les détails du produit ne sont pas disponibles."},
      "Chat about this order": {'ar': "محادثة حول هذا الطلب", 'sw': "Zungumza kuhusu agizo hili", 'fr': "Discuter de cette commande"},
      "Notifications": {'ar': "الإشعارات", 'sw': "Arifa", 'fr': "Notifications"},
      "No notifications yet.": {'ar': "لا توجد إشعارات حتى الآن.", 'sw': "Bado hakuna arifa.", 'fr': "Aucune notification pour le moment."},
      "Sign in to view your notifications.": {'ar': "سجّل الدخول لعرض إشعاراتك.", 'sw': "Ingia ili kuona arifa zako.", 'fr': "Connectez-vous pour voir vos notifications."},
      "No linked order or product is available for this notification.": {'ar': "لا يوجد طلب أو منتج مرتبط بهذا الإشعار.", 'sw': "Hakuna agizo au bidhaa inayohusishwa na arifa hii.", 'fr': "Aucune commande ni aucun produit associé à cette notification."},
      "Open notifications inbox": {'ar': "فتح صندوق الإشعارات", 'sw': "Fungua kikasha cha arifa", 'fr': "Ouvrir la boîte de réception des notifications"},
      "Manage administrators & support team": {'ar': "إدارة المسؤولين وفريق الدعم", 'sw': "Simamia wasimamizi na timu ya usaidizi", 'fr': "Gérer les administrateurs et l’équipe d’assistance"},
      "Customer complaints & suggestions": {'ar': "شكاوى العملاء واقتراحاتهم", 'sw': "Malalamiko na mapendekezo ya wateja", 'fr': "Réclamations et suggestions des clients"},
      "Approve seller applications": {'ar': "الموافقة على طلبات البائعين", 'sw': "Idhinisha maombi ya wauzaji", 'fr': "Approuver les demandes des vendeurs"},
      "Manage orders & sales": {'ar': "إدارة الطلبات والمبيعات", 'sw': "Simamia maagizo na mauzo", 'fr': "Gérer les commandes et les ventes"},
      "Owner: approve 5% seller commission collection": {'ar': "المالك: اعتماد تحصيل عمولة البائع 5٪", 'sw': "Mmiliki: idhinisha ukusanyaji wa kamisheni ya 5%", 'fr': "Propriétaire : approuver l’encaissement de la commission vendeur de 5 %"},
      "Owner: review Super Seller payments": {'ar': "المالك: مراجعة مدفوعات البائع المميز", 'sw': "Mmiliki: kagua malipo ya Super Seller", 'fr': "Propriétaire : vérifier les paiements Super Seller"},
      "Everything you need,\nin one marketplace.": {'ar': "كل ما تحتاجه، في سوق واحد.", 'sw': "Kila unachohitaji, katika soko moja.", 'fr': "Tout ce dont vous avez besoin, sur une seule marketplace."},
      "Shop local. Live better.": {'ar': "تسوّق محليًا. عش أفضل.", 'sw': "Nunua karibu. Ishi vizuri.", 'fr': "Achetez local. Vivez mieux."},
      "Popular near you": {'ar': "الأكثر رواجًا بالقرب منك", 'sw': "Maarufu karibu nawe", 'fr': "Populaires près de chez vous"},
      "Your cart": {'ar': "سلة مشترياتك", 'sw': "Kikapu chako", 'fr': "Votre panier"},
      "Your cart is empty": {'ar': "سلة مشترياتك فارغة", 'sw': "Kikapu chako ni tupu", 'fr': "Votre panier est vide"},
      "Subtotal": {'ar': "المجموع الفرعي", 'sw': "Jumla ndogo", 'fr': "Sous-total"},
      "Continue to checkout": {'ar': "متابعة إتمام الشراء", 'sw': "Endelea kulipa", 'fr': "Continuer vers le paiement"},
      "Checkout": {'ar': "إتمام الشراء", 'sw': "Malipo", 'fr': "Paiement"},
      "Full name": {'ar': "الاسم الكامل", 'sw': "Jina kamili", 'fr': "Nom complet"},
      "Enter your name": {'ar': "أدخل اسمك", 'sw': "Weka jina lako", 'fr': "Saisissez votre nom"},
      "Phone number": {'ar': "رقم الهاتف", 'sw': "Nambari ya simu", 'fr': "Numéro de téléphone"},
      "Enter a valid phone number": {'ar': "أدخل رقم هاتف صحيحًا", 'sw': "Weka nambari sahihi ya simu", 'fr': "Saisissez un numéro de téléphone valide"},
      "Delivery option": {'ar': "خيار التوصيل", 'sw': "Chaguo la usafirishaji", 'fr': "Option de livraison"},
      "Delivery to my address": {'ar': "التوصيل إلى عنواني", 'sw': "Niletee kwenye anwani yangu", 'fr': "Livrer à mon adresse"},
      "Choose your region and district": {'ar': "اختر المنطقة والحي", 'sw': "Chagua mkoa na wilaya", 'fr': "Choisissez votre région et district"},
      "Pickup from seller": {'ar': "الاستلام من البائع", 'sw': "Kuchukua kwa muuzaji", 'fr': "Retrait chez le vendeur"},
      "I will collect the item myself": {'ar': "سأستلم المنتج بنفسي", 'sw': "Nitachukua bidhaa mwenyewe", 'fr': "Je récupérerai l’article moi-même"},
      "Region (Mkoa)": {'ar': "المنطقة (Mkoa)", 'sw': "Mkoa", 'fr': "Région (Mkoa)"},
      "District / Area (Wilaya)": {'ar': "المنطقة / الحي (Wilaya)", 'sw': "Wilaya / Eneo", 'fr': "District / Zone (Wilaya)"},
      "Ward / Local area (Kata)": {'ar': "الحارة / المنطقة المحلية (Kata)", 'sw': "Kata / Eneo la karibu", 'fr': "Quartier / zone locale (Kata)"},
      "Street, neighbourhood or landmark (optional)": {'ar': "الشارع أو الحي أو علامة مميزة (اختياري)", 'sw': "Mtaa, kitongoji au alama ya karibu (si lazima)", 'fr': "Rue, quartier ou repère (facultatif)"},
      "House number, street or nearby landmark": {'ar': "رقم المنزل أو الشارع أو علامة قريبة", 'sw': "Namba ya nyumba, mtaa au alama ya karibu", 'fr': "Numéro, rue ou repère à proximité"},
      "No delivery address is needed for pickup.": {'ar': "لا يلزم عنوان توصيل عند الاستلام.", 'sw': "Anwani ya usafirishaji haihitajiki kwa kuchukua mwenyewe.", 'fr': "Aucune adresse de livraison n’est nécessaire pour le retrait."},
      "Payment method": {'ar': "طريقة الدفع", 'sw': "Njia ya malipo", 'fr': "Mode de paiement"},
      "Cash on delivery": {'ar': "الدفع عند الاستلام", 'sw': "Lipa unapopokea", 'fr': "Paiement à la livraison"},
      "Pay when you receive or collect your order.": {'ar': "ادفع عند استلام طلبك أو جمعه.", 'sw': "Lipa unapopokea au kuchukua agizo lako.", 'fr': "Payez à la réception ou au retrait de votre commande."},
      "NMB Bank transfer": {'ar': "تحويل بنكي عبر NMB", 'sw': "Uhamisho wa benki ya NMB", 'fr': "Virement bancaire NMB"},
      "Vodacom Lipa": {'ar': "Vodacom Lipa", 'sw': "Vodacom Lipa", 'fr': "Vodacom Lipa"},
      "Mixx by Yas": {'ar': "Mixx by Yas", 'sw': "Mixx by Yas", 'fr': "Mixx by Yas"},
      "Payment transaction reference (after payment)": {'ar': "مرجع المعاملة (بعد الدفع)", 'sw': "Namba ya kumbukumbu ya malipo", 'fr': "Référence de transaction (après paiement)"},
      "Enter transaction ID / reference": {'ar': "أدخل رقم المعاملة أو المرجع", 'sw': "Weka kitambulisho au kumbukumbu ya muamala", 'fr': "Saisissez l’identifiant ou la référence de transaction"},
      "Order confirmed": {'ar': "تم تأكيد الطلب", 'sw': "Agizo limethibitishwa", 'fr': "Commande confirmée"},
      "Your order reference code is:": {'ar': "رمز مرجع طلبك هو:", 'sw': "Namba ya kumbukumbu ya agizo lako ni:", 'fr': "Le code de référence de votre commande est :"},
      "One or more attached photos could not be uploaded.": {'ar': "تعذر رفع صورة أو أكثر من الصور المرفقة.", 'sw': "Picha moja au zaidi hazikuweza kupakiwa.", 'fr': "Une ou plusieurs photos jointes n’ont pas pu être envoyées."},
      "No orders yet": {'ar': "لا توجد طلبات حتى الآن", 'sw': "Bado hakuna maagizo", 'fr': "Aucune commande pour le moment"},
      "Super Seller is active": {'ar': "اشتراك Super Seller نشط", 'sw': "Super Seller iko hai", 'fr': "Super Seller est actif"},
      "Join Super Seller": {'ar': "اشترك في Super Seller", 'sw': "Jiunge na Super Seller", 'fr': "Rejoindre Super Seller"},
      "My seller commission": {'ar': "عمولتي كبائع", 'sw': "Kamisheni yangu ya muuzaji", 'fr': "Ma commission vendeur"},
      "Standard commission: 5% of item value; delivery fees are excluded. Super Seller members are exempt while their approved membership is active. Commission is recorded after order completion; cancelled, returned or refunded orders are reversed.": {'ar': "العمولة القياسية 5٪ من قيمة المنتج ولا تشمل التوصيل. يُعفى أعضاء Super Seller أثناء سريان اشتراكهم المعتمد. تُسجّل العمولة بعد اكتمال الطلب، وتُعكس للطلبات الملغاة أو المرتجعة أو المستردة.", 'sw': "Kamisheni ya kawaida ni 5% ya thamani ya bidhaa bila ada ya usafirishaji. Wanachama wa Super Seller hawalipi wakati uanachama wao ulioidhinishwa unaendelea. Kamisheni hurekodiwa baada ya agizo kukamilika; maagizo yaliyoghairiwa, kurejeshwa au kufidiwa hubatilishwa.", 'fr': "La commission standard est de 5 % de la valeur de l’article, hors livraison. Les membres Super Seller en sont exonérés pendant leur adhésion approuvée. La commission est enregistrée après exécution de la commande ; les commandes annulées, retournées ou remboursées sont contrepassées."},
      "Close": {'ar': "إغلاق", 'sw': "Funga", 'fr': "Fermer"},
      "Open customer complaints inbox": {'ar': "فتح صندوق شكاوى العملاء", 'sw': "Fungua kikasha cha malalamiko ya wateja", 'fr': "Ouvrir la boîte des réclamations clients"},
      "Approve seller": {'ar': "الموافقة على البائع", 'sw': "Idhinisha muuzaji", 'fr': "Approuver le vendeur"},
      "Review / reply": {'ar': "مراجعة / رد", 'sw': "Kagua / jibu", 'fr': "Examiner / répondre"},
      "Update status": {'ar': "تحديث الحالة", 'sw': "Sasisha hali", 'fr': "Mettre à jour le statut"},
      "Customer support": {'ar': "دعم العملاء", 'sw': "Usaidizi kwa wateja", 'fr': "Assistance client"},
      "Administrator": {'ar': "مسؤول الإدارة", 'sw': "Msimamizi", 'fr': "Administrateur"},
      "Save": {'ar': "حفظ", 'sw': "Hifadhi", 'fr': "Enregistrer"},
      "Cancel": {'ar': "إلغاء", 'sw': "Ghairi", 'fr': "Annuler"},
      "Send": {'ar': "إرسال", 'sw': "Tuma", 'fr': "Envoyer"},
      "Rate this seller after purchase": {'ar': "قيّم هذا البائع بعد الشراء", 'sw': "Mpe muuzaji alama baada ya kununua", 'fr': "Évaluer ce vendeur après l’achat"},
      "Chat with seller": {'ar': "محادثة البائع", 'sw': "Zungumza na muuzaji", 'fr': "Discuter avec le vendeur"},
      "Add to cart": {'ar': "أضف إلى السلة", 'sw': "Ongeza kwenye kikapu", 'fr': "Ajouter au panier"},
      "Added to cart": {'ar': "تمت الإضافة إلى السلة", 'sw': "Imeongezwa kwenye kikapu", 'fr': "Ajouté au panier"},
      'Shop':{'ar':'السوق','sw':'Soko','fr':'Boutique'},'Saved':{'ar':'المحفوظات','sw':'Zilizohifadhiwa','fr':'Enregistrés'},'Cart':{'ar':'السلة','sw':'Kikapu','fr':'Panier'},'Orders':{'ar':'الطلبات','sw':'Maagizo','fr':'Commandes'},'Account':{'ar':'حسابي','sw':'Akaunti','fr':'Compte'},
      'Search products...':{'ar':'ابحث عن المنتجات...','sw':'Tafuta bidhaa...','fr':'Rechercher des produits...'},'WELCOME TO SOKOLINK':{'ar':'أهلاً بك في سوكو لينك','sw':'KARIBU SOKOLINK','fr':'BIENVENUE CHEZ SOKOLINK'},'Your market. Your choice.':{'ar':'سوقك.. اختيارك','sw':'Soko lako. Chaguo lako.','fr':'Votre marché. Votre choix.'},
      'Welcome to SokoLink':{'ar':'أهلاً بك في سوكو لينك','sw':'Karibu SokoLink','fr':'Bienvenue sur SokoLink'},'Test server connection':{'ar':'اختبار الاتصال بالخادم','sw':'Jaribu muunganisho','fr':'Tester la connexion'},'Sign in with email':{'ar':'الدخول بالبريد الإلكتروني','sw':'Ingia kwa barua pepe','fr':'Se connecter par e-mail'},'Sign out':{'ar':'تسجيل الخروج','sw':'Toka','fr':'Se déconnecter'},'Add a product':{'ar':'أضف منتجاً','sw':'Ongeza bidhaa','fr':'Ajouter un produit'},'Choose your background':{'ar':'اختر خلفية التطبيق','sw':'Chagua mandhari','fr':'Choisir l’arrière-plan'},'Language':{'ar':'اللغة','sw':'Lugha','fr':'Langue'},'Classic Tanzania':{'ar':'ألوان تنزانيا الكلاسيكية','sw':'Rangi za Tanzania','fr':'Tanzanie classique'},'Green & Blue':{'ar':'الأخضر والأزرق','sw':'Kijani na bluu','fr':'Vert et bleu'},'Soft Gradient':{'ar':'تدرج هادئ','sw':'Mchanganyiko laini','fr':'Dégradé doux'}
    };
    return words[key]?[appLanguage]??key;
  }

  Future<void> _loadProducts() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('sokotena_my_products');
    if (raw != null) {
      final decoded = jsonDecode(raw) as List;
      if (mounted) setState(() { myProducts = decoded.map((e)=>Product.fromJson(Map<String,dynamic>.from(e))).toList(); productsLoaded = true; });
    } else if (mounted) { setState(()=>productsLoaded=true); }
    await _loadOnlineProducts();
    await _loadOnlineOrders();
  }

  Future<void> _loadOnlineProducts({bool loadMore = false}) async {
    if (!supabaseReady || (loadMore && (loadingMoreProducts || !hasMoreProducts))) return;
    if (loadMore && mounted) setState(() => loadingMoreProducts = true);
    try {
      const pageSize = 40;
      final start = loadMore ? productsOffset : 0;
      final rows = await Supabase.instance.client
          .from('marketplace_products')
          .select('id,name,category,emoji,price_amount,price_currency,country_code,location,description,image_url,image_urls,video_url,condition,featured_until,is_super_seller_featured')
          .eq('is_active', true)
          .eq('country_code', countryCode)
          .order('is_super_seller_featured', ascending: false)
          .order('created_at', ascending: false)
          .range(start, start + pageSize - 1);
      final online = rows.map<Product>((row) => Product(
        row['id'].toString(), row['name'] ?? '', row['category'] ?? 'Other', row['emoji'] ?? '🛍️',
        (row['price_amount'] ?? 0).toString(), row['location'] ?? '', row['description'] ?? '',
        imageUrl: row['image_url'] as String?,
        imageUrls: List<String>.from(row['image_urls'] ?? (row['image_url']==null?[]:[row['image_url']])),
        videoUrl: row['video_url'] as String?, condition: row['condition'] as String?,
      )).toList();
      if (mounted) setState(() {
        myProducts = loadMore ? [...myProducts, ...online] : online;
        productsOffset = start + online.length;
        hasMoreProducts = online.length == pageSize;
        loadingMoreProducts = false;
      });
    } catch (e) {
      // Backward-compatible Tanzania read while the country/currency migration
      // is awaiting deployment. Kenya requires the new schema and never falls
      // back to TZS products.
      if (countryCode == 'TZ') {
        try {
          const pageSize = 40;
          final start = loadMore ? productsOffset : 0;
          final legacyRows = await Supabase.instance.client
              .from('products')
              .select('id,name,category,emoji,price_tzs,location,description,image_url,image_urls,video_url,condition')
              .eq('is_active', true)
              .order('created_at', ascending: false)
              .range(start, start + pageSize - 1);
          final legacyProducts = legacyRows.map<Product>((row) => Product(
            row['id'].toString(), row['name'] ?? '', row['category'] ?? 'Other',
            row['emoji'] ?? '🛍️', (row['price_tzs'] ?? 0).toString(),
            row['location'] ?? '', row['description'] ?? '',
            imageUrl: row['image_url'] as String?,
            imageUrls: List<String>.from(row['image_urls'] ?? (row['image_url']==null?[]:[row['image_url']])),
            videoUrl: row['video_url'] as String?, condition: row['condition'] as String?,
          )).toList();
          if (mounted) setState(() {
            myProducts = loadMore ? [...myProducts, ...legacyProducts] : legacyProducts;
            productsOffset = start + legacyProducts.length;
            hasMoreProducts = legacyProducts.length == pageSize;
            loadingMoreProducts = false;
          });
          return;
        } catch (legacyError) {
          debugPrint('SokoLink legacy Tanzania products: $legacyError');
        }
      }
      if (mounted) setState(() => loadingMoreProducts = false);
      debugPrint('SokoLink online products: $e');
    }
  }

  Future<void> _loadOnlineOrders() async {
    final user = supabaseReady ? Supabase.instance.client.auth.currentUser : null;
    if (user == null) return;
    try {
      final rows = await Supabase.instance.client.from('orders')
          .select('id,order_number,customer_id,customer_name,customer_phone,delivery_address,delivery_notes,payment_method,payment_status,payment_reference,subtotal_tzs,delivery_fee_tzs,total_tzs,status,created_at,order_items(id,product_id,seller_id,product_name,unit_price_tzs,quantity,line_total_tzs,products(name,category,description,condition,image_url,image_urls,location),seller:profiles!order_items_seller_id_fkey(full_name))')
          .eq('customer_id', user.id).order('created_at', ascending: false).limit(50);
      final loaded = rows.map<LocalOrder>((row) {
        final items = (row['order_items'] as List? ?? []).map((item) => (item['product_name'] ?? 'Item').toString() + ' x' + (item['quantity'] ?? 1).toString()).join(', ');
        return LocalOrder(row['order_number']?.toString() ?? row['id'].toString(), row['customer_name']?.toString() ?? '', row['customer_phone']?.toString() ?? '', row['delivery_address']?.toString() ?? '', items, (row['total_tzs'] ?? 0).toString(), const [], online: true, id: row['id']?.toString(), status: (row['status'] ?? 'pending').toString(), details: Map<String, dynamic>.from(row));
      }).toList();
      if (mounted) setState(() { orders..clear()..addAll(loaded); });
    } catch (e) { debugPrint('SokoLink online orders: $e'); }
  }
  Future<void> _saveProducts() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('sokotena_my_products', jsonEncode(myProducts.map((p)=>p.toJson()).toList()));
  }
  final cats = [
    'All',
    'Phones & Tablets',
    'Computers & Accessories',
    'TVs & Audio',
    'Cameras & Photography',
    'Video Games & Consoles',
    'Home Appliances',
    'Furniture',
    'Home & Garden',
    'Kitchen & Dining',
    'Clothing',
    'Shoes',
    'Bags & Accessories',
    'Watches & Jewellery',
    'Baby & Kids',
    'Toys & Games',
    'Sports & Outdoors',
    'Vehicles',
    'Motorcycles & Scooters',
    'Car Parts & Accessories',
    'Bicycles',
    'Tools & Equipment',
    'Building Materials',
    'Books & Stationery',
    'Musical Instruments',
    'Business & Industrial Equipment',
    'Agriculture & Farming',
    'Pets & Pet Supplies',
    'Health & Beauty',
    'Collectibles & Antiques',
    'Other',
  ];
  final Map<String, List<String>> regionDistricts = {
    "Dodoma": ["Kondoa", "Mpwapwa", "Kongwa", "Chamwino", "Dodoma Urban", "Bahi", "Chemba"],
    "Arusha": ["Monduli", "Meru", "Arusha Urban", "Karatu", "Ngorongoro", "Arusha", "Longido"],
    "Kilimanjaro": ["Rombo", "Mwanga", "Same", "Moshi", "Hai", "Moshi Urban", "Siha"],
    "Tanga": ["Lushoto", "Korogwe", "Muheza", "Tanga Urban", "Pangani", "Handeni", "Kilindi", "Mkinga", "Korogwe Township Authority", "Handeni Mji"],
    "Morogoro": ["Kilosa", "Morogoro", "Kilombero", "Ulanga", "Morogoro Urban", "Mvomero", "Gairo"],
    "Pwani": ["Bagamoyo", "Kibaha", "Kisarawe", "Mkuranga", "Rufiji", "Mafia", "Kibaha Urban"],
    "Dar es Salaam": ["Kinondoni", "Ilala", "Temeke"],
    "Lindi": ["Kilwa", "Lindi", "Nachingwea", "Liwale", "Ruangwa", "Lindi Urban"],
    "Mtwara": ["Mtwara", "Newala", "Masasi", "Tandahimba", "Mtwara Urban", "Nanyumbu", "Masasi  Township Authority"],
    "Ruvuma": ["Tunduru", "Songea", "Mbinga", "Songea Urban", "Namtumbo", "Nyasa"],
    "Iringa": ["Iringa", "Mufindi", "Iringa Urban", "Kilolo", "Mafinga Township Authority"],
    "Mbeya": ["Chunya", "Mbeya", "Kyela", "Rungwe", "Mbarali", "Mbeya Urban"],
    "Songwe": ["Songwe", "Ileje", "Mbozi", "Momba", "Tunduma"],
    "Singida": ["Iramba", "Singida", "Manyoni", "Singida Urban", "Ikungi", "Mkalama"],
    "Tabora": ["Nzega", "Igunga", "Uyui", "Urambo", "Sikonge", "Tabora Urban", "Kaliua"],
    "Rukwa": ["Kalambo", "Sumbawanga", "Nkasi", "Sumbawanga Urban"],
    "Kigoma": ["Kibondo", "Kasulu", "Kigoma", "Kigoma  Urban", "Uvinza", "Buhigwe", "Kakonko", "Kasulu Township Authority"],
    "Shinyanga": ["Shinyanga Urban", "Kishapu", "Shinyanga", "Kahama", "Kahama Township Authority"],
    "Kagera": ["Karagwe", "Bukoba", "Muleba", "Biharamulo", "Ngara", "Bukoba Urban", "Missenyi", "Kyerwa"],
    "Mwanza": ["Ukerewe", "Magu", "Nyamagana", "Kwimba", "Sengerema", "Ilemela", "Misungwi"],
    "Mara": ["Tarime", "Serengeti", "Musoma", "Bunda", "Rorya", "Butiam", "Musoma Urban"],
    "Manyara": ["Babati", "Hanang", "Mbulu", "Simanjiro", "Kiteto", "Babati Urban"],
    "Njombe": ["Njombe Urban", "Wanging'ombe", "Makete", "Njombe", "Ludewa", "Makambako Township Authority"],
    "Katavi": ["Mpanda Urban", "Mpanda", "Mlele"],
    "Simiyu": ["Bariadi", "Itilima", "Meatu", "Maswa", "Busega"],
    "Geita": ["Geita", "Nyang'hwale", "Mbogwe", "Bukombe", "Chato"],
    "Kaskazini Unguja": ["Kaskazini A", "Kaskazini B"],
    "Kusini Unguja": ["Kati", "Kusini"],
    "Mjini Magharibi": ["Magharibi", "Mjini"],
    "Kaskazini Pemba": ["Wete", "Micheweni"],
    "Kusini Pemba": ["Chake Chake", "Mkoani"],
  };
  final Map<String, List<String>> regionDistrictWards = {
    "Dodoma|Kondoa": ["Bumbuta", "Pahi", "Haubi", "Kalamba", "Kwadelo", "Masange", "Kikilo", "Bereko", "Kisese", "Kikore", "Serya", "Kilimani", "Chemchem", "Hondo mairo", "Bolisa", "Kinyasi", "Salanka", "Itololo", "Itaswi", "Suruke", "Kingale", "Kondoa mjini", "Kolo", "Changaa", "Thawi", "Mnenia", "Soera", "Busi"],
    "Dodoma|Mpwapwa": ["Mazae", "Vingh'awe", "Matomondo", "Kimagai", "Kibakwe", "Lumuma", "Luhundwa", "Massa", "Ipera", "Rudi", "Mlunduzi", "Wotta", "Mima", "Berege", "Chunyu", "Mbuga", "Godegode", "Mpwapwa", "Lupeta", "Gulwe", "Nghambi", "Chitemo", "Iwondo", "Kingiti", "Lufu", "Pwaga", "Galigali", "Mtera", "Chipogoro", "Malolo"],
    "Dodoma|Kongwa": ["Kongwa", "Sejeli", "Hogoro", "Zoissa", "Mkoka", "Njoge", "Mtanana", "Pandambili", "Mlali", "Iduo", "Sagara", "Kibaigwa", "Ugogoni", "Chamkoroma", "Makawa", "Chitego", "Matongoro", "Ngomai", "Songambele", "Chiwe", "Lenjulu", "Nghumbi"],
    "Dodoma|Chamwino": ["Haneti", "Segala", "Itiso", "Dabalo", "Membe", "Msanga", "Chilonwa", "Buigiri", "Majeleko", "Manchali", "Ikowa", "Msamalo", "Igandu", "Muungano", "Mvumi Makulu", "Handali", "Mvumi Mission", "Idifu", "Makang'wa", "Iringamvumi", "Manzase", "Fufu", "Mlowa Bwawani", "Mpwayungu", "Nghambaku", "Chinugulu", "Manda", "Huzi", "Loje", "Chiboli", "Nhinhi", "Zajilwa"],
    "Dodoma|Dodoma Urban": ["Viwandani", "Uhuru", "Chamwino", "Kiwanja cha ndege", "Makole", "Miyuji", "Msalato", "Makutupora", "Chihanga", "Hombolo", "Ipala", "Nzuguni", "Dom-Makulu", "Mtumba", "Kikombo", "Ngh'ongh'onha", "Mpunguzi", "Tambukareli", "Kilimani", "Kikuyu Kusini", "Kikuyu Kaskazini", "Mkonze", "Mbabala", "Zuzu", "Hazina", "Madukani", "Majengo", "Kizota", "Nala", "Mbalawala", "Ntyuka", "Chigongwe", "Chang'ombe", "Iyumbu", "Chahwa", "Mnadani", "Ipagala"],
    "Dodoma|Bahi": ["Makanda", "Lamaiti", "Babayu", "Zanka", "Msisi", "Mundemu", "Bahi", "Mpamantwa", "Ibihwa", "Ilindi", "Kigwe", "Chikola", "Chipanga", "Chali", "Nondwa", "Mpalanga", "Ibugule", "Chibelela", "Mwitikira", "Mtitaa"],
    "Dodoma|Chemba": ["Makorongo", "Ovada", "Msaada", "Kimaha", "Churuku", "Songoro", "Mondo", "Dalai", "Mrijo", "Chandama", "Goima", "Chemba", "Paranga", "Gwandi", "Farkwa", "Mpendo", "Sanzawa", "Kwamtoro", "Lalta", "Jangalo"],
    "Arusha|Monduli": ["Engaruka", "Monduli juu", "Engutoto", "Monduli Mjini", "Moita", "Sepeko", "Lolkisale", "Makuyuni", "Esilalei", "Mto wa Mbu", "Lepurko", "Meserani", "Mswakini", "Majengo", "Selela"],
    "Arusha|Meru": ["Ngarenanyuki", "Leguruki", "King'ori", "Maji ya chai", "Kikatiti", "Maroroni", "Makiba", "Mbuguni", "Kikwe", "Usariver", "Nkoaranga", "Poli", "Seela Sing'isi", "Akheri", "Nkoanrua", "Songoro", "Nkoarisambu"],
    "Arusha|Arusha Urban": ["Kati", "Kaloleni", "Sekei", "Kimandolu", "Baraa", "Oloirieni", "Themi", "Lemara", "Terrat", "Sokoni I", "Daraja Mbili", "Unga Ltd", "Sombetini", "Ngarenaro", "Levolosi", "Engutoto", "Elerai", "Olasiti", "Moshono"],
    "Arusha|Karatu": ["Karatu", "Endamarariek", "Buger", "Endabash", "Kansay", "Baray", "Mang'ola", "Daa", "Oldean", "Qurus", "Ganako", "Rhotia", "Mbulumbulu", "Endamaghang"],
    "Arusha|Ngorongoro": ["Orgosorok", "Digodigo", "Oldonyo Sambu", "Pinyinyi", "Sale", "Malambo", "Naiyobi", "Nainokanoka", "Olbalbal", "Ngorongoro", "Endulen", "Kakesio", "Arash", "Soitsambu", "Engusero Sambu", "Oloirien", "Samunge", "Alailelai", "Maalon", "Ololosokwan", "Oloipiri"],
    "Arusha|Arusha": ["Olkokola", "Ilkiding'a", "Bangata", "Sokon II", "Oltoroto", "Moivo", "Kiranyi", "Kimnyaki", "Oltrumet", "Mwandeti", "Mussa", "Kisongo", "Mateves", "Oljoro", "Bwawani", "Nduruma", "Mlangarini", "Sambasha", "Olorieni", "Olmotonyi", "Oldonyosambu"],
    "Arusha|Longido": ["Kitumbeine", "Engikaret", "Eleng'ata Dapash", "Ilorienito", "Gelai Meirugoi", "Gelai lumbwa", "Matale", "Engarenaibor", "Mundarara", "Kimokouwa", "Namanga", "Orbomba", "Longido", "Tingatinga", "Olmolog", "Kamwanga"],
    "Kilimanjaro|Rombo": ["Mamsera", "Mahida", "Mengwe", "Keni Mengeni", "Aleni", "Shimbi", "Makiidi", "Kelamfua Mokala", "Ushiri Ikuini", "Mrao Keryo", "Kirwa Keni", "Katangara Mrere", "Kisale Msaranga", "Olele", "Kirongo Samanga", "Kitirima Kingachi", "Ubetu Kahe", "Nanjara Reha", "Tarakea Motamburu", "Motamburu Kitendeni", "Marangu Kitowo", "Ngoyoni", "Manda", "Holili"],
    "Kilimanjaro|Mwanga": ["Kileo", "Mwanga", "Msangeni", "Kifula", "Kighare", "Kirongwe", "Kwakoa", "Lembeni", "Jipe", "Mwaniko", "Chomvu", "Ngujini", "Kirya", "Kilomeni", "Shighatini", "Lang'ata", "Mgagao", "Toloha", "Kigoningoni", "Kivisini"],
    "Kilimanjaro|Same": ["Same", "Ruvu", "Njoro", "Kisiwani", "Msindo", "Mshewa", "Mhezi", "Mwembe", "Vudee", "Vuje", "Bombo", "Mtii", "Maore", "Ndungu", "Kihurio", "Bendera", "Myamba", "Mpinji", "Bwambo", "Vunta", "Chome", "Suji", "Makanya", "Hedaru", "Kirangare", "Kisima", "Stesheni", "Vumari", "Mabilioni", "Kalemawe", "Lugulu"],
    "Kilimanjaro|Moshi": ["Mwika Kusini", "MwikaKaskazini", "Mamba Kaskazini", "Mamba Kusini", "Marangu Mashariki", "Marangu Magharibi", "Makuyuni", "Kilema Kaskazini", "Kilema Kusini", "KiruaVunjo Mashariki", "KiruaVunjo Magharibi", "Kahe", "Kahe Mashariki", "Old Moshi Mashariki", "Old Moshi Magharibi", "Mbokomu", "Uru Mashariki", "Uru Shimbwe", "Uru Kusini", "Uru Kaskazini", "Mabogini", "Arusha Chini", "Kibosho Mashariki", "Kibosho Kati", "Kibosho Magharibi", "Kindi", "KiruaVunjo Kusini", "Kirima", "Okaoni", "Kimochi", "Kilema Kati"],
    "Kilimanjaro|Hai": ["Machame Mashariki", "Machame Kusini", "Machame Kaskazini", "Machame Magharibi", "Machame Uroki", "Masama Mashariki", "Masama Magharibi", "Masama Kusini", "Masama Rundugai", "Hai Mjini", "Masama Kati", "Machame Weruweru", "KIA", "Machame Narumu"],
    "Kilimanjaro|Moshi Urban": ["Kilimanjaro", "Njoro", "Mji Mpya", "Majengo", "Mawenzi", "Rau", "Korongoni", "Kiusa", "Bondeni", "Pasua", "Kaloleni", "Kiboriloni", "Msaranga", "Karanga", "Longuo B", "Miembeni", "Mfumuni", "Soweto", "Boma Mbuzi", "Ng'ambo", "Shirimatunda"],
    "Kilimanjaro|Siha": ["Ndumeti", "Ngarenairobi", "Gararagua", "Sanya Juu", "Biriri", "Makiwaru", "Nasai", "Livishi", "Ivaeny", "Kashisha", "Karansi", "Olkolili"],
    "Tanga|Lushoto": ["Lushoto", "Gare", "Kwai", "Ubiri", "Soni", "Vuga", "Mponde", "Mamba", "Mbuzii", "Tamota", "Bumbuli", "Funta", "Mayo", "Baga", "Milingano", "Mgwashi", "Mtae", "Sunga", "Rangwi", "Mnazi", "Lunguza", "Mbaramo", "Mng'aro", "Mlalo", "Mwangoi", "Shume", "Malindi", "Hemtoye", "Malibwi", "Mlola", "Makanya", "Ngwelo", "Kilole", "Kwekanga", "Lukozi", "Manolo", "Dule \"M\"", "Kwemshasha", "Nkongoi", "Dule \"B\"", "Maheza ngulu", "Usambara", "Ngulwi", "Kwemashai"],
    "Tanga|Korogwe": ["Mashewa", "Kizara", "Magoma", "Kerenge", "Kwagunda", "Mnyuzi", "Vugiri", "Dindira", "Bungu", "Lutindi", "Makuyuni", "Chekelei", "Mombo", "Mkalamo", "Mkomazi", "Kwashemshi", "Mpale", "Mswaha", "Magamba Kwalukonge", "Mazinde"],
    "Tanga|Muheza": ["Misozwe", "Pande Darajani", "Ngomeni", "Kigombe", "Lusanga", "Kicheba", "Magoroto", "Magila", "Mbaramo", "Majengo", "Masuguru", "Tingeni", "Kilulu", "Mkuzi", "Mtindiro", "Kwafungo", "Songa", "Bwembwera", "Potwe", "Nkumba", "Kisiwani", "Misalai", "Zirai", "Mbomole", "Amani", "Tongwe", "Mhamba", "Kwakifua", "Kwemkabala", "Genge", "Tanganyika", "Mpapayu", "Mlingano"],
    "Tanga|Tanga Urban": ["Central", "Majengo", "Nguvumali", "Chumbageni", "Ngamiani Kaskazini", "Ngamiani Kati", "Ngamiani Kusini", "Usagara", "Makorora", "Mzingani", "Msambweni", "Mwanzange", "Tangasisi", "Mabawa", "Tongoni", "Marungu", "Pongwe", "Maweni", "Duga", "Mzizima", "Mabokweni", "Kirare", "Kiomoni", "Chongoleani"],
    "Tanga|Pangani": ["Pangani Mashariki", "Pangani Magharibi", "Bweni", "Madanga", "Kimang'a", "Bushiri", "Mwera", "Tungamaa", "Kipumbwi", "Mikunguni", "Ubangaa", "Mkwaja", "Mkalamo"],
    "Tanga|Handeni": ["Segera", "Ndolwa", "Mazingara", "Kwamsisi", "Kwasunga", "Kwaluguru", "Kang'ata", "Kwamkonje", "Kwachaga", "Sindeni", "Misima", "Kiva", "Kabuku", "Kwamatuku", "Kwedizinga", "Mgambo", "Komkonga", "Mkata", "Kabuku ndani", "Kwamgwe"],
    "Tanga|Kilindi": ["Lwande", "Kikunde", "Songe", "Pagwi", "Masagalu", "Kimbe", "Kilindi", "Negero", "Mkindi", "Mvungwe", "Kwediboma", "Saunyi", "Jaila", "Msanja", "Kisangasa", "Mabalanga", "Kibirashi", "Kilwa", "Tunguli", "Kwekivu"],
    "Tanga|Mkinga": ["Mwakijembe", "Mkinga", "Duga", "Moa", "Manza", "Kwale", "Mtimbwani", "Gombero", "Mhinduro", "Maramba", "Kigongoi", "Daluni", "Bosha", "Mapatano", "Bwiti", "Mnyenzani", "Doda", "Boma", "Parungu Kasera", "Mayomboni", "Sigaya"],
    "Tanga|Korogwe Township Authority": ["Ngombezi", "Mtonga", "Magunga", "Kwamndolwa", "Old Korogwe", "Manundu", "Kilole", "Kwamsisi"],
    "Tanga|Handeni Mji": ["Malezi", "Kwenjugo", "Mabanda", "Konje", "Mlimani", "Msasa", "Kideleko", "Kwamagome", "Vibaoni", "Chanika", "Mdoe", "Kwediyamba"],
    "Morogoro|Kilosa": ["Mabula", "Maguha", "Berega", "Magubike", "Mamboya", "Dumila", "Magole", "Msowero", "Rudewa", "Chanzulu", "Kimamba 'A'", "Kimamba ' B '", "Mbumi", "Mkwatani", "Magomeni", "Kasiki", "Mabwerebwere", "Kilangali", "Mikumi", "Ruhembe", "Kidodi", "Vidunda", "Malolo", "Kisanga", "Uleling'ombe", "Ulaya", "Zombo", "Lumuma", "Masanze", "Lumbiji", "Kitete", "Madoto", "Tindiga", "Ruaha", "Kidete"],
    "Morogoro|Morogoro": ["Kasanga", "Kolero", "Mvuha", "Selembala", "Bwaki la Chini", "Bwakila Juu", "Kisaki", "Mngazi", "Singisa", "Mkambarani", "Mikese", "Kidugalo", "Mkulazi", "Ngerengere", "Tununguo", "Kiroka", "Mkuyuni", "Tegetero", "Kibogwa", "Kibungo Juu", "Kisemu", "Lundi", "Mtombozi", "Tawa", "Matuli", "Gwata", "Konde", "Bungu", "Kinole"],
    "Morogoro|Kilombero": ["Kidatu", "Sanje", "Mkula", "Mang'ula", "Kisawasawa", "Kiberege", "Kibaoni", "Ifakara", "Lumemo", "Idete", "Mbingu", "Mofu", "Mchombe", "Chisano", "Mlimba", "Utengule", "Masagati", "Uchindile", "Chita"],
    "Morogoro|Ulanga": ["Minepa", "Lupiro", "Kichangani", "Msogezi", "Vigoi", "Mahenge", "Isongo", "Ruaha", "Chirombola", "Sali", "Euga", "Mwaya", "Lukande", "Mbuga", "Ilonga", "Kilosa kwa Mpepo", "Ngoheranga", "Biro", "Malinyi", "Sofi", "Usangule", "Mtimbira", "Itete", "Iragua"],
    "Morogoro|Morogoro Urban": ["Sabasaba", "Uwanja wa Taifa", "Kiwanja Cha Ndege", "Mji Mpya", "Kingo", "Mji Mkuu", "Sultan Area", "Mafiga", "Mazimbu", "Mwembesongo", "Kichangani", "Kilakala", "Boma", "Mlimani", "Mbuyuni", "Kingolwira", "Bigwa", "Mzinga", "Kihonda"],
    "Morogoro|Mvomero": ["Mvomero", "Hembeti", "Maskati", "Kibati", "Sungaji", "Mhonda", "Diongoya", "Mtibwa", "Kanga", "Bunduki", "Kikeo", "Langali", "Tchenzema", "Mzumbe", "Mlali", "Doma", "Melela"],
    "Morogoro|Gairo": ["Chakwale", "Iyogwe", "Idibo", "Kibedya", "Msingisi", "Gairo", "Rubeho", "Mandege", "Chagongwe", "Chanjale", "Nongwe"],
    "Pwani|Bagamoyo": ["Kiwangwa", "Msata", "Miono", "Mkange", "Magomeni", "Dunda", "Kiromo", "Zinga", "Yombo", "Vigwaza", "Talawanda", "Bwilingu", "Lugoba", "Ubenazomozi", "Kibindu", "Fukayose", "Kerege", "Pera", "Msoga", "Kimange", "Mandera", "Mbwewe"],
    "Pwani|Kibaha": ["Gwata", "Dutumi", "Magindu", "Soga", "Kikongo", "Ruvu", "Mlandizi", "Kwala", "Kilangalanga", "Janga", "Bokomnemela"],
    "Pwani|Kisarawe": ["Kisarawe", "Msimbu", "Masaki", "Kibuta", "Marumbo", "Maneromango", "Msanga", "Marui", "Cholesamvula", "Vikumbulu", "Mafizi", "Kurui", "Mzenga", "Vihingo", "Kiluvya"],
    "Pwani|Mkuranga": ["Mkuranga", "Tambani", "Vikindu", "Mbezi", "Shungubweni", "Kisiju", "Magawa", "Kitomondo", "Lukanga", "Nyamato", "Kimanzichana", "Mkamba", "Panzuo", "Bupu", "Mwarusembe", "Vianzi", "Njia nne", "Kiparang'anda"],
    "Pwani|Rufiji": ["Ikwiriri", "Mgomba", "Umwe", "Utete", "Mkongo", "Ngorongo", "Mwaseni", "Kibiti", "Bungu", "Mahege", "Mchukwi", "Chumbi", "Mbwara", "Mtunda", "Ruaruke", "Salale", "Mbuchi", "Kiongoroni", "Maparoni", "Chemchem", "Ngarambe", "Dimani", "Mtawanya", "Mjawa", "Mlanzi", "Mwambao"],
    "Pwani|Mafia": ["Kanga", "Kirongwe", "Baleni", "Ndagoni", "Kilindoni", "Miburani", "Kiegeani", "Jibondo"],
    "Pwani|Kibaha Urban": ["Pangani", "Mailimoja", "Tumbi", "Picha ya Ndege", "Mkuza", "Kibaha", "Msangani", "Kongowe", "Misugusugu", "Visiga", "Mbwawa"],
    "Dar es Salaam|Kinondoni": ["Magomeni", "Makurumla", "Ndugumbi", "Tandale", "Mwananyamala", "Msasani", "Kinondoni", "Mzimuni", "Kigogo", "Mabibo", "Manzese", "Ubungo", "Kibamba", "Goba", "Kawe", "Kunduchi", "Mbweni", "Bunju", "Makuburi", "Mburahati", "Makumbusho", "Sinza", "Kijitonyama", "Kimara", "Mikocheni", "Mbezi", "Hananasifu", "Saranga", "Kwembe", "Msigani", "Mbezi Juu", "Makongo", "Mabwepande", "Wazo"],
    "Dar es Salaam|Ilala": ["Ukonga", "Pugu", "Msongola", "Tabata", "Kinyerezi", "Ilala", "Mchikichini", "Vingunguti", "Kipawa", "Buguruni", "Kariakoo", "Jangwani", "Gerezani", "Kisutu", "Mchafukoge", "Upanga Mashariki", "Upanga Magharibi", "Kivukoni", "Kiwalani", "Segerea", "Kitunda", "Chanika", "Kivule", "Gongolamboto", "Majohe", "Kimanga"],
    "Dar es Salaam|Temeke": ["Kigamboni", "Vijibweni", "Kibada", "Kisarawe II", "Somangila", "Kimbiji", "Mbagala", "Chamazi", "Yombo Vituka", "Charambe", "Toangoma", "Miburani", "Temeke", "Mtoni", "Keko", "Kurasini", "Azimio", "Tandika", "Sandali", "Chang'ombe", "Mbagala Kuu", "Makangarawe", "Pemba Mnazi", "Mjimwema", "Tungi", "Kijichi", "Mianzini", "Kiburugwa", "Buza", "Kilakala"],
    "Lindi|Kilwa": ["Tingi", "Miteja", "Mingumbi", "Kinjumbi", "Chumo", "Kipatimu", "Kandawale", "Njinjo", "Mitole", "Miguruwe", "Likawage", "Nanjirinji", "Kirnjernje", "Mandawa", "Lihimalyao", "Pande", "Kikole", "Kivinjesingino", "Songosongo", "Masoko", "Kibata"],
    "Lindi|Lindi": ["Mipingo", "Kitomanga", "Mchinga", "Kilolambwani", "Kilangala", "Kiwalala", "Navanga", "Mnolela", "Sudi", "Nachunyu", "Mtama", "Nyangao", "Namupa", "Nyengedi", "Mtua", "Nahukahuka", "Nyangamara", "Mandwanga", "Mnara", "Chiponda", "Pangatena", "Longa", "Rutamba", "Milola", "Kiwawa", "Mtumbya", "Matimba", "Nangaru", "Majengo", "Namangale"],
    "Lindi|Nachingwea": ["Nambambo", "Kilimanihewa", "Ruponda", "Minero Miembeni", "Namapwia", "Kipara Mnero", "Lionja", "Namikango", "Nditi", "Kilima Rondo", "Mbondo", "Kiegei", "Mkoka", "Chiola", "Mpiruka", "Nangowe", "Mkotokuyana", "Naipanga", "Stesheni", "Naipingo", "Mtua", "Minerongongo", "Matekwe", "Marambo", "Namatula", "Ndomoni"],
    "Lindi|Liwale": ["Liwale Mjini", "Mihumo", "Ngongowele", "Mlembwe", "Makata", "Barikiwa", "Mkutano", "Mbaya", "Kimambi", "Kiangara", "Kibutuka", "Nangano", "Mpigamiti", "Mirui", "Liwale 'B'", "Mangirikiti", "Nangando", "Likongowele", "Kichonda", "Lilombe"],
    "Lindi|Ruangwa": ["Ruangwa", "Mbekenyera", "Nkowe", "Malolo", "Luchelegwa", "Chienjele", "Namichiga", "Narung'ombe", "Makanjiro", "Likunja", "Mnacho", "Mandawa", "Nambilanje", "Chunyu", "Mandarawe", "Nachingwea", "Matambarale", "Chibula", "Nandagala", "Nanganga", "Chinongwe"],
    "Lindi|Lindi Urban": ["Ndoro", "Makonde", "Mikumbi", "Mitandi", "Rahaleo", "Mwenge", "Matopeni", "Wailes", "Nachingwea", "Rasbura", "Mtanda", "Jamhuri", "Msinjahili", "Mingoyo", "Ng'apa", "Tandangongoro", "Chikonji", "Mbanja"],
    "Mtwara|Mtwara": ["Madimba", "Ziwani", "Nanguruwe", "Mahurunga", "Kitaya", "Kiromba", "Njengwa", "Nitekela", "Nanyamba", "Mtiniko", "Dihimba", "Mnima", "Kitere", "Ndumbwe", "Mayanga", "Naumbu", "Chawi", "Namtumbuka", "Libobe", "Mpapura", "Muungano", "Mbawala", "Msanga Mkuu", "Tangazo", "Kiyanga", "Milango Minne", "Mbembaleo", "Mtimbwilimbwi"],
    "Mtwara|Newala": ["Luchindu", "Makote", "Nanguruwe", "Mkunya", "Mcholi I", "Namiyonga", "Mnekachi", "Chitekete", "Mnyambe", "Chilangala", "Mkoma II", "Kitangari", "Malatu", "Mchemo", "Mtopwa", "Chiwonga", "Maputi", "Makukwe", "Mkwedu", "Mcholi II", "Mtonya", "Makonga", "Nakahako", "Chihangu", "Nambali", "Nandwahi", "Mtunguru", "Mdimba MpeleMpele"],
    "Mtwara|Masasi": ["Namatutwe", "Namajani", "Mlingula", "Chiwale", "Lukuledi", "Mpanyani", "Chigugu", "Mwena", "Nanganga", "Chiwata", "Mkundi", "Mkululu", "Nanjota", "Chiungutwa", "Mbuyuni", "Lipumburu", "Sindano", "Namalenga", "Mchauru", "Mnavira", "Chikolopola", "Lulindi"],
    "Mtwara|Tandahimba": ["Tandahimba", "Kitama", "Michenjele", "Mihambwe", "Mkoreha", "Maundo", "Naputa", "Namikupa", "Mnyawa", "Mkundi", "Lukokoda", "Mahuta", "Nanhyanga", "Chingungwe", "Mdimba Mnyoma", "Milongodi", "Lyenje", "Chaume", "Mkonjowano", "Luagala", "Ngunja", "Mkwiti", "Litehu", "Nambahu", "Miuta", "Kwanyama", "Mchichira", "Chikongola", "Dinduma", "Mdumbwe"],
    "Mtwara|Mtwara Urban": ["Majengo", "Chikongola", "Likombe", "Railway", "Shangani", "Vigaeni", "Chuno", "Jangwani", "Kisungule", "Mitengo", "Mtonya", "Ufukoni", "Magengeni", "Rahaleo", "Naliendele"],
    "Mtwara|Nanyumbu": ["Mangaka", "Nangomba", "Lumesule", "Likokona", "Sengenya", "Mnanje", "Mikangaula", "Maratani", "Nandete", "Mkonona", "Nanyumbu", "Masuguru", "Chipuputa", "Napacho"],
    "Mtwara|Masasi  Township Authority": ["Mwenge Mtapika", "Temeke", "Mkuti", "Mpindimbi", "Nyasa", "Marika", "Mkomaindo", "Mtandi", "Jida", "Migongo", "Mwenge", "Sululu"],
    "Ruvuma|Tunduru": ["Kalulu", "Ligunga", "Mlingoti  Mashariki", "Mindu", "Ngapa", "Nakapanya", "Muhuwesi", "Tuwemacho", "Ligoma", "Misechela", "Namasakata", "Mtina", "Mchesi", "Lukumbule", "Nalasi-Magharibi", "Mchoteka", "Marumba", "Mbesa", "Mlingoti  Magharibi", "Kidodoma", "Nandembo", "Nampungu", "Matemanga", "Namwinyu", "Mbati", "Nalasi Mashariki", "Mchuluka", "Namiungo", "Jakika", "Masonya", "Sisikwasisi", "Mchangani", "Majengo", "Nanjoka", "Nakayaya"],
    "Ruvuma|Songea": ["Wino", "Ndongosi", "Matumbi", "Mpandangino", "Gumbiro", "Mpitimbi", "Muhuruku", "Magagura", "Litisha", "Kilagano", "Maposeni", "Peramiho", "Mahanje", "Matimira", "Mtyangimbole", "Mkongotema", "Mbinga Mhalule"],
    "Ruvuma|Mbinga": ["Ruanda", "Litumbandyosi", "Kigonsera", "Kihangi Mahuka", "Utiri", "Mbinga Mjini", "Kilimani", "Mbangamao", "Kihungu", "Kikolo", "Kambarage", "Mapera", "Kipapa", "Kipololo", "Nyoni", "Luwaita", "Maguu", "Kitumbalomo", "Mkako", "Mikalanga", "Langiro", "Mbuji", "Litembo", "Ngima", "Myangayanga", "Mkumbi", "Linda", "Matiri", "Ukata", "Kitanda", "Kitura", "Namswea", "Mpepai", "Mpapa"],
    "Ruvuma|Songea Urban": ["Mjini", "Majengo", "Misufini", "Mfaranyaki", "Lizaboni", "Matarawe", "Bombambili", "Matogoro", "Ruvuma", "Subira", "Ruhuwiko", "Mshangano", "Mletele", "Seedfarm", "Tanga", "Msamala", "Mwengemshindo", "Mjimwema", "Mateka", "Ndilimalitembo", "Lilambo"],
    "Ruvuma|Namtumbo": ["Rwinga", "Mkongo", "Ligera", "Lusewa", "Magazini", "Msindo", "Luchili", "Namabengo", "Kitanda", "Luegu", "Namtumbo", "Mgombasi", "Litola", "Likuyuseka", "Mputa", "Hanga", "Limamu", "Mchomoro"],
    "Ruvuma|Nyasa": ["Liparamba", "Tingi", "Chiwanda", "Mtipwili", "Kingerikiti", "Luhangarasi", "Kilosa", "Mbambabay", "Lipingo", "Liuli", "Kihagara", "Ngumbo", "Liwundi", "Mbaha", "Lituhi"],
    "Iringa|Iringa": ["Kalenga", "Kiwere", "Nzihi", "Ulanda", "Mseke", "Maguliwa", "Mgama", "Ifunda", "Lumuli", "Maboga", "Wasa", "Mahuninga", "Idodi", "Mlowa", "Itunundu", "Ilolo Mpya", "Nduli", "Kihorogota", "Izazi", "Malenga Makali", "Nyang'oro", "Luhota", "Lyamgungwe", "Mlenge", "Migoli"],
    "Iringa|Mufindi": ["Kiyowela", "Makungu", "Mninga", "Kasanga", "Igowole", "Mtambula", "Itandula", "Mbalamaziwa", "Idunda", "Malangali", "Nyololo", "Ihowanza", "Ikweha", "Sadani", "Igombavanu", "Bumilayinga", "Mtwango", "Isalavanu", "Rungemba", "Ifwagi", "Mdabulo", "Ihalimba", "Kibengu", "Mapanda", "Mpanga", "Ihanu", "Luhanga"],
    "Iringa|Iringa Urban": ["Kihesa", "Mtwivila", "Gangilonga", "Kitanzini", "Ruaha", "Mshindo", "Mivinjeni", "Mlandege", "Mwangata", "Kwakilosa", "Makorongoni", "Ilala", "Mkwawa", "Kitwiru", "Isakalilo", "Nduli"],
    "Iringa|Kilolo": ["Image", "Irole", "Ilula", "Uhambingeto", "Udekwa", "Mahenge", "Mtitu", "Dabaga", "Ukumbi", "Ukwega", "Boma la Ng'ombe", "Idete", "Masisiwe", "Ng'uruhe", "Ng'ang'ange", "Ihimbo", "Lugalo", "Nyalumbu", "Mlafu", "Ibumu", "Ruaha Mbuyuni", "Kimala"],
    "Iringa|Mafinga Township Authority": ["Sao Hill", "Boma", "Kinyanambo"],
    "Mbeya|Chunya": ["Kambikatoto", "Mafyeko", "Matwiga", "Mtanila", "Lupatingatinga", "Luwalaje", "Sangambi", "Itewe", "Chokaa", "Mbugani", "Chalangwa", "Ifumbo", "Mamba", "Mkola", "Makongorosi", "Matundasi"],
    "Mbeya|Mbeya": ["Ihango", "Ulenje", "Tembela", "Ijombe", "Santilya", "Ilembo", "Iwiji", "Isuto", "Igale", "Iwindi", "Utengule Usongwe", "Mshewe", "Ikukwa", "Iyunga Mapinduzi", "Bonde la Songwe", "Inyala", "Ilungu", "Maendeleo", "Swaya", "Masoko", "Itawa", "Nsalala", "Lwanjiro", "Itewe", "Igoma"],
    "Mbeya|Kyela": ["Lusungo", "Makwale", "Matema", "Mwaya", "Ndobo", "Kajunjumele", "Bujonde", "Ikolo", "Katumbasongwe", "Ngana", "Busale", "Ipande", "Ikama", "Ipinda", "Ngonga", "Ikimba", "Itope", "Muungano", "Talatala", "Kyela"],
    "Mbeya|Rungwe": ["Swaya", "Masebe", "Suma", "Kandete", "Luteba", "Mpombo", "Isange", "Kabula", "Lwangwa", "Lufilyo", "Itete", "Kisegese", "Lupata", "Kambasegela", "Masukulu", "Kisiba", "Masoko", "Bujela", "Ilima", "Kisondela", "Ikuti", "Malindo", "Mpuguso", "Kikole", "Lufingo", "Nkunga", "Kyimo", "Kinyala", "Kiwira", "Isongole", "Ikama", "Ibighi", "Bagamoyo", "Kawetele", "Bulyaga", "Msasani", "Makandana"],
    "Mbeya|Mbarali": ["Luhanga", "Madibira", "Mawindi", "Ihahi", "Mapogoro", "Chimala", "Utengule Usangu", "Ruiwa", "Mahongole", "Ubaruku", "Igurusi", "Kongolo", "Mwatenga", "Imalilosongwe", "Igava", "Ipwani", "Itambaleo", "Miyombweni", "Rujewa", "Lugelele"],
    "Mbeya|Mbeya Urban": ["Sisimba", "Isanga", "Iganzo", "Mwansekwa", "Itagano", "Itezi", "Nsalaga", "Igawilo", "Iganjo", "Uyole", "Iduda", "Mwasanga", "Tembela", "Ilomba", "Mwakibete", "Ilemi", "Isyesye", "Ruanda", "Iyela", "Sinde", "Maanga", "Mbalizi RD", "Forest", "Mabatini", "Nzovwe", "Kalobe", "Iyunga", "Iwambi", "Itende", "Iziwa", "Nsoho", "Majengo", "Ghana", "Nonde", "Itiji", "Maendeleo"],
    "Songwe|Songwe": ["Kanga", "Galula", "Mbuyuni", "Totowe", "Namkukwe", "Mkwajuni", "Mbangala", "Kapalala", "Gua", "Ngwala", "Ifyenkenya", "Magamba", "Saza", "Mwambani"],
    "Songwe|Ileje": ["Itumba", "Itale", "Ibaba", "Ndola", "Luswisi", "Ngulilo", "Lubanda", "Ngulugulu", "Sange", "Ikinga", "Kafule", "Malangali", "Bupigu", "Isongole", "Chitete", "Mbebe", "Mlale", "Kalembo"],
    "Songwe|Mbozi": ["Ihanda", "Bara", "Nanyala", "Nambinzo", "Itaka", "Isansa", "Ruanda", "Iyula", "Nyambili", "Mlangali", "Myovizi", "Igamba", "Halungu", "Msia", "Mlowo", "Ipunga", "Isandula", "Vwawa"],
    "Songwe|Momba": ["Chilulumo", "Kamsamba", "Ivuna", "Mpapa", "Mkulwe", "Chitete", "Msangano", "Chiwezi", "Nkangamo", "Ndalembo", "Kapele", "Nzoka", "Myunga"],
    "Songwe|Tunduma": ["Tunduma"],
    "Singida|Iramba": ["Urughu", "Mtekente", "Mtoa", "Mgongo", "Shelui", "Ntwike", "Tulya", "Kidaru", "Kisiriri", "Kiomboi", "Kinampanda", "Ulemo", "Kyengege", "Ndago", "Mbelekese", "Kaselya", "Ndulungu"],
    "Singida|Singida": ["Mudida", "Makuro", "Ikhanoda", "Mwasauya", "Msange", "Maghojoa", "Itaja", "Ngimu", "Mughunga", "Mgori", "Mughamo", "Kinyagigi", "Merya", "Kinyeto", "Ntonge", "Ilongero", "Mrama", "Kijota", "Mtinko", "Ughandi", "Msisi"],
    "Singida|Manyoni": ["Manyoni", "Solya", "Makuru", "Chikuyu", "Makanda", "Kintinku", "Mvumi", "Majiri", "Sasajila", "Idodyandole", "Chikola", "Heka", "Nkonko", "Sanza", "Isseke", "Rungwa", "Mgandu", "Itigi Mjini", "Ipande", "Sanjaranda", "Aghondi", "Mkwese", "Muhalala", "Saranda", "Makutupora", "Sasilo", "Mwamagembe", "Mitundu", "Kitaraka", "Itigi Majengo"],
    "Singida|Singida Urban": ["Mtipa", "Mughanga", "Mitunduru", "Majengo", "Umyambwa", "Mungu maji", "Unyamikumbi", "Mtamaa", "Kindai", "Ipembe", "Utemini", "Mwankoko", "Mandewa", "Minga", "Misuna", "Uhamaka"],
    "Singida|Ikungi": ["Puma", "Kituntu", "Mungaa", "Siuyu", "Kikio", "Lighwa", "Misughaa", "Ntuntu", "Dung'unyi", "Mang'onyi", "Mkiwa", "Issuna", "Unyahati", "Ikungi", "Iglansoni", "Iseke", "Ihanja", "Minyughe", "Muhintiri", "Iyumbu", "Mgungira", "Mwaru", "Ighombwe", "Mtunduru", "Sepuka", "Irisya"],
    "Singida|Mkalama": ["Mpambala", "Mwangeza", "Mwanga", "Nkinto", "Ibaga", "Gumanga", "Msingi", "Nduguti", "Ilunda", "Kinyangiri", "Iguguno", "Miganga", "Matongo", "Kikhonda"],
    "Tabora|Nzega": ["Puge", "Nkiniziwa", "Budushi", "Mwakashanhala", "Tongi", "Mizibaziba", "Milambo Itobo", "Magengati", "Ndala", "Nzega Mjini", "Wela", "Mbogwe", "Miguwa", "Itilo", "Muhugi", "Utwigu", "Ijanija", "Nzegandogo", "Lusu", "Nata", "Isanzu", "Itobo", "Mwangoye", "Sigili", "Mwamala", "Igusule", "Shigamba", "Kasela", "Karitu", "Bukene", "Mogwa", "Mambali", "Kahamanhalanga", "Uduka", "Semembela", "Isagenhe", "Ikindwa"],
    "Tabora|Igunga": ["Igunga", "Itumba", "Bukoko", "Isakamaliwa", "Nyandekwa", "Nanga", "Nguvumoja", "Mbutu", "Kining'inila", "Igurubi", "Mwamashimba", "Kinungu", "Ntobo", "Itunduru", "Mwamashiga", "Choma", "Mwashiku", "Ziba", "Ndembezi", "Nkinga", "Ngulu", "Simbo", "Igowero", "Mwisi", "Chabutwa", "Sungwizi"],
    "Tabora|Uyui": ["Lutende", "Kizengi", "Goweko", "Igalula", "Ilolanguru", "Mabama", "Ndono", "Ufuluma", "Usagari", "Ibiri", "Bukumbi", "Ikongolo", "Upuge", "Magiri", "Isikizya", "Shitage", "Loya", "Miswaki", "Tura", "Nsololo", "Kigwa", "Miyenze", "Nsimbo", "Ibelamilundi"],
    "Tabora|Urambo": ["Kapilula", "Urambo", "Vumilia", "Muungano", "Songambele", "Uyogo", "Kiloleni", "Ussoke", "Uyumbu", "Ugalla", "Usisya", "Utundu", "Kasisi", "Imalamakoye", "Nsenda", "Ukondamoyo"],
    "Tabora|Sikonge": ["Tutuo", "Chabutwa", "Kaloleli", "Kipanga", "Sikonge", "Kitunda", "Kiloli", "Kipili", "Pangale", "Ipole", "Ngoywa", "Kisanga", "Misheni", "Mole", "Mpombwe", "Usunga", "Igigwa"],
    "Tabora|Tabora Urban": ["Kanyenye", "Gongoni", "Mbugani", "Chemchem", "Tambukareli", "Kiloleni", "Mtendeni", "Isevya", "Ipuli", "Cheyo", "Kitete", "Ng`ambo", "Malolo", "Kakola", "Uyui", "Itonjanda", "Ndevelwa", "Itetemia", "Tumbi", "Kalunde", "Misha", "Kabila", "Ikomwa", "Ifucha", "Ntalikwa"],
    "Tabora|Kaliua": ["Ukumbi Siganga", "Zugimlole", "Ushokola", "Ugunga", "Kaliua", "Usinge", "Igagala", "Kamsekwa", "Kazaroho", "Igwisi", "Uyowa", "Silambo", "Kashishi", "Sasu", "Seleli", "Ichemba", "Mwongozo", "Kanoge", "Kanindo", "Milambo", "Igombe Mkulu"],
    "Rukwa|Kalambo": ["Kasanga", "Mkowe", "Msanzi", "Matai", "Sopa", "Mwazye", "Katazi", "Mwimbi", "Mabwekenya", "Mwembenkoswe", "Legeza Mwendo", "Ulumi", "Mnamba", "Katete", "Kisumba", "Mkali", "Kilesha"],
    "Rukwa|Sumbawanga": ["Mfinga", "Laela", "Muze", "Mtowisa", "Milepa", "Sandulula", "Kaengesa", "Mpui", "Msanda Muungano", "Ilemba", "Kipeta", "Kaoze", "Miangalua", "Kalambanzite", "Lusaka"],
    "Rukwa|Nkasi": ["Korongwe", "Mtenga", "Mkwamba", "Chala", "Kipande", "Isale", "Kate", "Sintali", "Kala", "Wampembe", "Ninde", "Kirando", "Kabwe", "Kipili", "Nkandasi", "Namanyere", "Nkomolo"],
    "Rukwa|Sumbawanga Urban": ["Malangali", "Mazwi", "Izia", "Katandala", "Old Sumbawanga", "Kizwite", "Ntendo", "Senga", "Mollo", "Pito", "Milanzi", "Matanga", "Kasense", "Majengo", "Chanji"],
    "Kigoma|Kibondo": ["Misezero", "Bitare", "Kibondo", "Murungu", "Busagara", "Rugongwe", "Busunzu", "Kumsenga", "Kizazi", "Mabamba", "Bunyambo", "Itaba", "Kitahana"],
    "Kigoma|Kasulu": ["Kitanga", "Heru Shingo", "Nyamidaho", "Kitagata", "Nyachenda", "Buhoro", "Nyamnyusi", "Nyakitonto", "Kagerankanda", "Kurugongo", "Rungwe Mpya", "Asante Nyerere", "Titye", "Shunguliba", "Muzye", "Bugaga", "Kigembe", "Rusesa", "Kwaga"],
    "Kigoma|Kigoma": ["Kagunga", "Mkigo", "Mwamgongo", "Kalinzi", "Bitale", "Mkongoro", "Mahembe", "Matendo", "Mungonya", "Kagongo", "Mwandiga"],
    "Kigoma|Kigoma  Urban": ["Gungu", "Kibirizi", "Buhanda", "Businde", "Machinjioni", "Kagera", "Kasimbu", "Rubuga", "Kasingirima", "Majengo", "Kitongoni", "Kipampa", "Rusimbi", "Buzebazeba", "Mwanga Kusini", "Kigoma", "Bangwe", "Mwanga Kaskazini", "Katubuka"],
    "Kigoma|Uvinza": ["Kalya", "Buhingu", "Igalula", "Sigunga", "Sunuka", "Ilagala", "Simbo", "Kandaga", "Kazuramimba", "Uvinza", "Mganza", "Mtego wa Noti", "Nguruka", "Itebula"],
    "Kigoma|Buhigwe": ["Nyamugali", "Biharu", "Muyama", "Kajana", "Mugera", "Kilelema", "Munyegera", "Buhigwe", "Kibande", "Janda", "Munzeze", "Rusaba", "Muhinda", "Munanila", "Mwayaya"],
    "Kigoma|Kakonko": ["Nyabibuye", "Nyamtukuza", "Muhange", "Kasunga", "Kakonko", "Kiziguzigu", "Rugenge", "Kasanda", "Gwamumpu", "Katanga", "Mugunzu"],
    "Kigoma|Kasulu Township Authority": ["Muganza", "Kigondo", "Msambara", "Ruhita", "Nyumbigwa", "Murufiti", "Nyansha", "Kasulu Mjini", "Muhunga"],
    "Shinyanga|Shinyanga Urban": ["Mwamalili", "Kolandoto", "Ngokolo", "Ibadakuli", "Shinyanga Mjini", "Chamaguha", "Ibinzamata", "Kitangili", "Kizumbi", "Mwawaza", "Ndala", "Kambarage", "Chibe", "Lubaga", "Ndembezi", "Masekelo", "Old Shinyanga"],
    "Shinyanga|Kishapu": ["Bunambiyu", "Bubiki", "Songwa", "Seke Bugoro", "Mondo", "Mwadui Lohumbo", "Uchunga", "Kishapu", "Mwakipoya", "Shagihilu", "Somagedi", "Mwamalasa", "Masanga", "Lagana", "Mwamashele", "Ngofila", "Kiloleli", "Ukenyenge", "Talaga", "Itilima"],
    "Shinyanga|Shinyanga": ["Imesela", "Usule", "Ilola", "Didia", "Itwangi", "Tinde", "Mwakitolyoo", "Salawe", "Solwa", "Iselamagazi", "Lyabukande", "Mwantini", "Pandagichiza", "Mwamala", "Samuye", "Usanda", "Puni", "Nyida", "Nsalala", "Bukene", "Masengwa", "Mwenge", "Lyabusalu", "Mwalukwa", "Nyamalogo", "Lyamidati"],
    "Shinyanga|Kahama": ["Bulyanhulu", "Bugarama", "Lunguya", "Shilela", "Segese", "Mega", "Chela", "Busangi", "Ntobo", "Ngaya", "Bulige", "Kashishi", "Mwanase", "Mwalugulu", "Jana", "Isaka", "Chona", "Chambo", "Kisuke", "Mapamba", "Bukomela", "Ukune", "Igunda", "Kinamapula", "Igwamanoni", "Mpunze", "Sabasabini", "Idahina", "Bulungwa", "Nyankende", "Ulewe", "Ushetu", "Uyogo", "Ulowa", "Ubagwe"],
    "Shinyanga|Kahama Township Authority": ["Ngogwa", "Wendele", "Kinaga", "Isagehe", "Mondo", "Kagongwa", "Nyahanga", "Malunga", "Mhongolo", "Mwendakulima", "Zongomera", "Mhungula", "Nyihogo", "Nyasubi", "Kahama Mjini", "Majengo", "Busoka", "Kilago", "Iyenze", "Nyandekwa"],
    "Kagera|Karagwe": ["Igurwa", "Kanoni", "Kihanga", "Kituntu", "Chanika", "Kayanga", "Bugene", "Ndama", "Rugera", "Ihembe", "Nyaishozi", "Rugu", "Nyakasimbi", "Nyakakika", "Nyakabanga", "Bweranyange", "Kibondo", "Nyabiyonza", "Kiruruma", "Nyakahanga", "Ihanda", "Chonyonyo"],
    "Kagera|Bukoba": ["Rubafu", "Kishanje", "Kaagya", "Buhendangabo", "Nyakato", "Katoma", "Karabagaine", "Bujugo", "Maruku", "Kanyangereko", "Katerero", "Kemondo", "Nyakibimbili", "Ibwera", "Mikoni", "Butelankuzi", "Rubale", "Rukoma", "Kikomero", "Kibirizi", "Izimbya", "Butulage", "Ruhunga", "Mugajwale", "Kyamulaile", "Katoro", "Kaibanja", "Kasharu", "Kishogo"],
    "Kagera|Muleba": ["Muhutwe", "Mayondwe", "Goziba", "Kerebe", "Bumbire", "Ikuza", "Izigo", "Katoke", "Kagoma", "Kikuku", "Bureza", "Muleba", "Ikondo", "Buhangaza", "Mazinga", "Magata (Karutanga)", "Gwanseli", "Kibanga", "Kasharunga", "Rulanda", "Kimwani", "Nyakabango", "Kyebitembe", "Karambi", "Mubunda", "Bisheke", "Burungura", "Biirabo", "Mushabago", "Nyakatanga", "Ngenge", "Rutoro", "Kabirizi", "Nshamba", "Kashasha", "Ijumbi", "Kishanda", "Buganguzi", "Ibuga", "Bulyakashaju", "Kamachumu", "Ruhanga", "Mafumbo"],
    "Kagera|Biharamulo": ["Nyakahura", "Ruziba", "Biharamulo Mjini", "Bisibo", "Nyarubungo", "Nyamahanga", "Runazi", "Kabindi", "Nyamigogo", "Nyabusozi", "Nemba", "Lusahunga", "Kaniha", "Nyantakara", "Kalenge"],
    "Kagera|Ngara": ["Rusumo", "Nyakisasa", "Rulenge", "Keza", "Murusagamba", "Muganza", "Bugarama", "Bukiriro", "Kabanga", "Mabawe", "Kanazi", "Mugoma", "Kirushya", "Ntobeye", "Nyamiyaga", "Ngara Mjini", "Kibimba", "Mbuba", "Murukulazo", "Kasulo"],
    "Kagera|Bukoba Urban": ["Hamugembe", "Nshambya", "Buhemba", "Kahororo", "Kashai", "Miembeni", "Bilele", "Bakoba", "Ijuganyondo", "Kitendaguro", "Kibeta", "Kagondo", "Nyanga", "Rwamishenye"],
    "Kagera|Missenyi": ["Kakunyu", "Nsunga", "Mutukula", "Kassambya", "Minziro", "Ruzinga", "Kashenye", "Kanyigo", "Ishunju", "Buyango", "Bwanjai", "Ishozi", "Gera", "Bugandika", "Kitobo", "Bugorora", "Kyaka", "Mushasha", "Kilimilil", "Mabale"],
    "Kagera|Kyerwa": ["Isingiro", "Kaisho", "Rutunguru", "Kibingo", "Murongo", "Bugomora", "Kibale", "Mabira", "Businde", "Kamuli", "Nyakatuntu", "Kimuli", "Kikukuru", "Rwabwere", "Nkwenda", "Rukuraijo", "Songambele", "Kyerwa"],
    "Mwanza|Ukerewe": ["Nansio", "Kagera", "Nakatunguru", "Kakerege", "Bukongo", "Nkilizya", "Bukanda", "Mukituntu", "Igala", "Bwiro", "Muriti", "Ilangala", "Namilembe", "Nduruma", "Murutunguru", "Kagunguli", "Bukindo", "Namagondo", "Ngoma", "Bwisya", "Bukungu", "Nyamanga", "Bukiro", "Irugwa"],
    "Mwanza|Magu": ["Kisesa", "Bujashi", "Lutale", "Kongolo", "Nyanguge", "Kitongo Sim", "Mwamanga", "Kahangara", "Nyigogo", "Mwamabanza", "Sukuma", "Lubugu", "Ng'haya", "Nkungulu", "Jinjimili", "Shishani", "Magu Mjini", "Bukandwe"],
    "Mwanza|Nyamagana": ["Mkuyuni", "Igogo", "Pamba", "Nyamagana", "Mirongo", "Isamilo", "Mbugani", "Mahina", "Igoma", "Buhongwa", "Mkolani", "Butimba"],
    "Mwanza|Kwimba": ["Walla", "Bungulwa", "Sumve", "Mantare", "Ngulla", "Mwabomba", "Mwagi", "Iseni", "Nyambiti", "Maligisu", "Mwandu", "Malya", "Lyoma", "Mwang'halanga", "Nyamilama", "Mwakilambiti", "Hungumalwa", "Mwamala", "Kikubiji", "Mhande", "Bupamwa", "Fukalo", "Ng'hundi", "Igongwa", "Ngudu", "Bugando", "Nkalalo", "Mwankulwe", "Ilula", "Shilembo"],
    "Mwanza|Sengerema": ["Ibisabageni", "Nyamazugo", "Chifumfu", "Katunguru", "Kasungamile", "Nyamatongo", "Tabaruka", "Busisi", "Buyagu", "Igalula", "Kagunga", "Sima", "Nyakasunga", "Kalebezo", "Nyehunge", "Kafunzo", "Bupandwa", "Katwe", "Maisome", "Kazunzu", "Lugata", "Nyakaliro", "Nyakasasa", "Buzilasoga", "Nyanzenda", "Bulyaheke", "Irenza", "Kasenyi", "Mwambului", "Nyatukala", "Nyampulukano", "Nyampande", "Kishinda", "Igulumuki"],
    "Mwanza|Ilemela": ["Buswelu", "Nyakato", "Nyamanoro", "Kirumba", "Kitangiri", "Pasiansi", "Ilemela", "Bugogwa", "Sangabuye"],
    "Mwanza|Misungwi": ["Bulemeji", "Idetemya", "Usagara", "Ukiriguru", "Kanyelele", "Koromije", "Igokelo", "Mwaniko", "Misungwi", "Masasi", "Kijima", "Shilalo", "Buhingo", "Busongo", "Nhundulu", "Lubili", "Ilujamate", "Mbarika", "Sumbugu", "Kasololo", "Ilalambogo", "Isesa", "Gulumungu", "Mabuki", "Mondo", "Mamaye", "Fella"],
    "Mara|Tarime": ["Susuni", "Mwema", "Sirari", "Pemba", "Nyakonga", "Nyarero", "Nyamwaga", "Muriba", "Nyanungu", "Gorong'a", "Nyarokoba", "Kemambo", "Kibasuka", "Binagi", "Turwa", "Bomani", "Nyandoto", "Matongo", "Manga", "Bumera", "Komaswa", "Kiore", "Sabasaba", "Nyamisangura", "Kentare", "Nyamaranga", "Mbogi", "Genyange", "Nyansicha", "Itiryo"],
    "Mara|Serengeti": ["Kenyamonta", "Busawe", "Kisaka", "Kebanchabancha", "Ring'wani", "Rung'abure", "Machochwe", "Kisangura", "Mugumu", "Ikoma", "Natta", "Issenye", "Rigicha", "Nyambureti", "Nyamoko", "Manchira", "Kyambahi", "Nyamatare", "Majimoto", "Magange", "Nyansurura", "Mosongo", "Sedeco", "Mbalibali", "Stendi Kuu", "Geitasamo", "Morotonga", "Uwanja wa Ndege"],
    "Mara|Musoma": ["Bukumi", "Makojo", "Bwasi", "Bulinga", "Bukima", "Murangi", "Bugwema", "Nyamrandirira", "Nyambono", "Suguti", "Tegeruka", "Kiriba", "Busambara", "Mugango"],
    "Mara|Bunda": ["Nyamuswa", "Salama", "Mihingo", "Mugeta", "Hunyari", "Mcharo", "Sazira", "Kunzugu", "Bunda Mjini", "Guta", "Butimba", "Neruma", "Kibara", "Nansimo", "Kisorya", "Igundu", "Iramba", "Namhula", "Wariku", "Kabasa", "Nampindi", "Chitengule", "Kasuguti", "Balili", "Bunda Stoo", "Nyasura", "Nyamang'uta", "Ketare"],
    "Mara|Rorya": ["Kigunga", "Kirogo", "Nyamtinga", "Nyamagaro", "Nyahongo", "Mkoma", "Tai", "Bukura", "Roche", "Kitembe", "Mirare", "Goribe", "Ikoma", "Koryo", "Bukwe", "Nyathorogo", "Rabour", "Kisumwa", "Komuge", "Nyamunga", "Kyang'ombe"],
    "Mara|Butiam": ["Bwiregi", "Buswahili", "Nyamimange", "Sirorisimba", "Buhemba", "Mirwa", "Muriaza", "Butiama", "Masaba", "Kyanyari", "Kukirango", "Buruma", "Nyakatende", "Etaro", "Nyegina", "Nyankanga", "Bisumwa", "Bukabwa", "Butuguri", "Busegwe"],
    "Mara|Musoma Urban": ["Mukendo", "Mwigobero", "Iringo", "Kitaji", "Nyasho", "Bweri", "Nyakato", "Kigera", "Kamunyonge", "Nyamatare", "Mwisenge", "Buhare", "Makoko"],
    "Manyara|Babati": ["Magara", "Nkaiti", "Mwada", "Mamire", "Galapo", "Qashi", "Ayasanda", "Gidas", "Duru", "Riroda", "Arri", "Dareda", "Dabil", "Ufana", "Bashneti", "Madunga", "Kiru", "Magugu", "Endokise", "Boay", "Nar"],
    "Manyara|Hanang": ["Balagidalalu", "Gehandu", "Laghanga", "Getanuwas", "Hirbadaw", "Bassodesh", "Bassotu", "Gendabi", "Mogitu", "Giting", "Masakta", "Masqaroda", "Endasak", "Gidahababieg", "Maskron", "Hidet", "Simbay", "Sirop", "Gisambalang", "Nangwa", "Katesh", "Ganana", "Dirma", "Lalaji", "Endasiwold"],
    "Manyara|Mbulu": ["Daudi", "Bargish", "Gehandu", "Kainam", "Murray", "Ayamaami", "Uhuru", "Tlawi", "Bashay", "Dongobesh", "Tumati", "Maretadu", "Maghang", "Haydom", "Yaeda Chini", "Masieda", "Marang", "Gunyoda", "Nahasey", "Endamilay", "Yaeda Ampa", "Masqaroda", "Nambisi", "Dinamu", "Ayamohe", "Sanu Baray", "Imboru", "Endagikot", "Geterer", "Hayderer", "Eshkesh", "Gidihim"],
    "Manyara|Simanjiro": ["Orkesmet", "Loiborsiret", "Emboreet", "Terrat", "Oljoro  No. 5", "Shambarai", "Mererani", "Msitu wa Tembo", "Ngorika", "Liborsoit", "Ruvu Remiti", "Komolo", "Naisinyai", "Endiantu", "Endonyongijape", "Kitwai", "Naberera"],
    "Manyara|Kiteto": ["Kibaya", "Partimbo", "Makame", "Ndedo", "Kijungu", "Lengatei", "Sunya", "Dongo", "Songambele", "Dosidosi", "Engusero", "Matui", "Bwagamoyo", "Loolera", "Magungu", "Namelock", "Njoro", "Olboroti", "Chapakazi"],
    "Manyara|Babati Urban": ["Babati", "Mutuka", "Nangara", "Singe", "Bonga", "Bagara", "Sigino", "Maisaka"],
    "Njombe|Njombe Urban": ["Njombe Mjini", "Mjimwema", "Ramadhani", "Yakobi", "Kifanya", "Ihanga", "Iwungilo", "Luponde", "Matola", "Makowo", "Lugenge", "Uwemba", "Utalingolo"],
    "Njombe|Wanging'ombe": ["Saja", "Kijombe", "Wanging'ombe", "Ilembula", "Uhambule", "Usuka", "Igwachanya", "Mdandu", "Igima", "Imalinyi", "Ulembwe", "Makoga", "Kipengere", "Igosi", "Wangama", "Kidugala", "Luduga"],
    "Njombe|Makete": ["Lupalilo", "Mang'oto", "Iwawa", "Lupila", "Ukwama", "Bulongwa", "Kipagalo", "Iniho", "Ipelele", "Kigulu", "Matamba", "Mlondwe", "Kitulo", "Ikuwo", "Mfumbi", "Ipepo", "Mbalatse", "Tandala", "Luwumbu", "Isapulano", "Kigala", "Itundu"],
    "Njombe|Njombe": ["Mtwango", "Igongolo", "Kichiwa", "Ninga", "Ikuna", "Kidegembye", "Matembwe", "Lupembe", "Ikondo", "Mfriga", "Idamba"],
    "Njombe|Ludewa": ["Lumbila", "Kilondo", "Mawengi", "Lupanga", "Mlangali", "Milo", "Lugarawa", "Madope", "Madilu", "Mundindi", "Mavanga", "Ibumi", "Nkomang'ombe", "Luilo", "Masasi", "Manda", "Iwela", "Lupingu", "Ludewa", "Ludende", "Luana", "Makonde", "Mkongobaki", "Lifuma", "Ruhuhu"],
    "Njombe|Makambako Township Authority": ["Ubena", "Mjimwema", "Mlowa", "Lyamkena", "Mwembetogwa", "Mahongole", "Kitandililo", "Utengule"],
    "Katavi|Mpanda Urban": ["Kakese", "Misunkumilo", "Shanwe", "Makanyagio", "Kashaulili", "Mpanda Hotel", "Kawajense", "Nsemulwa", "Ilembo"],
    "Katavi|Mpanda": ["Mishamo", "Mpanda Ndogo", "Mwese", "Katuma", "Kabungu", "Sibwesa", "Ikola", "Karema", "Kapalamsenga"],
    "Katavi|Mlele": ["Kasokola", "Ugala", "Litapunga", "Mtapenda", "Inyonga", "Ilunde", "Ilela", "Utende", "Mamba", "Mbede", "Urwira", "Nsimbo", "Magamba", "Sitalike", "Usevya", "Kibaoni", "Machimboni", "Kapalala", "Itenka", "Ikuba", "Mwamapuli", "Majimoto", "Kasansa", "Nsenkwa"],
    "Simiyu|Bariadi": ["Nkindwabiye", "Mwaubinge", "Nkololo", "Mwaumatondo", "Madobana", "Nyangokolwa", "Somanda", "Bunamhala", "Sakwe", "Ngulyati", "Mhango", "Kilalo", "Kasoli", "Gambosi", "Guduwi", "Ikungulyabashashi", "Nyakabindi", "Dutwa", "Sapiwi", "Matongo", "Gilya", "Isanga", "Bariadi", "Malambo", "Sima"],
    "Simiyu|Itilima": ["Bumera", "Ikindiro", "Mwamtani", "Sagata", "Mwaswale", "Nkuyu", "Mhunze", "Migato", "Chinamili", "Ndolelezi", "Lagangabilili", "Budalabujiga", "Nkoma", "Mwalushu", "Mwamapalala", "Nyamalapa", "Lugulu", "Nhobora", "Zagayu", "Kinang'weli", "Mbita", "Sawida"],
    "Simiyu|Meatu": ["Mwanhuzi", "Nkoma", "Kimali", "Mwamishali", "Itinje", "Kisesa", "Mwandoya", "Lingeka", "Sakasaka", "Imalaseko", "Mwabuzo", "Mwamalole", "Mwanjolo", "Mwabuma", "Mwabusalu", "Lubiga", "Mwamanongu", "Nghoboko", "Bukundi", "Mwasengela", "Mwamanimba", "Tindabuligi", "Mwakisandu", "Mwangundo", "Mwanyahina"],
    "Simiyu|Maswa": ["Ng'wigwa", "Nguliguli", "Ipililo", "Senani", "Mwamanenge", "Sukuma", "Mpindo", "Dakama", "Lalago", "Budekwa", "Busilili", "Sengwa", "Masela", "Isanga", "Zanzui", "Mwamashimba", "Buchambi", "Kadoto", "Shishiyu", "Nyabubinza", "Mwang'honoli", "Kulimi", "Malampaka", "Badi", "Nyalikungu", "Binza"],
    "Simiyu|Busega": ["Shigala", "Badugu", "Nyaluhande", "Kiloleli", "Mwamanyili", "Kabita", "Kalemela", "Lamadi", "Lutubiga", "Mkula", "Ngasamo", "Malili", "Igalukilo"],
    "Geita|Geita": ["Kagu", "Bugulula", "Senga", "Kakubilo", "Nkome", "Katoma", "Nzera", "Lwezera", "Kamhanga", "Bugalama", "Lubanga", "Isulwabutunde", "Kasamwa", "Bung'wangoko", "Bulela", "Ihanamilo", "Nyanguku", "Kamena", "Nyamalimbe", "Bujula", "Bukoli", "Butobela", "Nyarugusu", "Nyakamwaga", "Lwamgasa", "Kaseme", "Busanda", "Katoro", "Nyamigota", "Nyakagomba", "Nyachiluluma", "Bukondo", "Chigunga", "Mtakuja", "Kalangalala"],
    "Geita|Nyang'hwale": ["Shabaka", "Busolwa", "Kakura", "Nyugwa", "Bukwimba", "Kafita", "Kharumwa", "Izunya", "Mwingiro", "Nyabulanda", "Nyang'hwale", "Nyijundu"],
    "Geita|Mbogwe": ["Nanda", "Ikobe", "Lulembela", "Ikunguigazi", "Isebya", "Ilolangulu", "Mbogwe", "Mgemo", "Ushirika", "Nyasato", "Lugunga", "Nyakafulu", "Bukandwe", "Ng'homolwa", "Masumbwe", "Iponya"],
    "Geita|Bukombe": ["Runzewe Mashariki", "Runzewe Magharibi", "Namonge", "Uyovu", "Busonzo", "Ng'anzo", "Butinzya", "Ushirombo", "Lyambamgongo", "Bukombe", "Bugelenga", "Iyogelo", "Igulwa"],
    "Geita|Chato": ["Muganza", "Bwongera", "Kigongo", "Nyamirembe", "Ichwankima", "Kachwamba", "Kasenga", "Ilemela", "Chato", "Muungano", "Bwina", "Katende", "Ilyamchele", "Bukome", "Buziku", "Nyarutembo", "Makurugusi", "Buseresere", "Butengorumasa", "Iparamasa", "Bwanga", "Bwera"],
    "Kaskazini Unguja|Kaskazini A": ["Mkokotoni", "Mto wa Pwani", "Pale", "Kivunge", "Tumbatu Gomani", "Jongowe", "Mkwajuni", "Kibeni", "Muwange", "Pitanazako", "Potowa", "Fukuchani", "Kidoti", "Tazari", "Kigunda", "Nungwi", "Matemwe", "Kijini", "Pwani Mchangani", "Gamba", "Moga", "Chaani Masingini", "Mcheza Shauri", "Chaani Kubwa", "Kikobweni", "Bandamaji", "Kinyasini", "Kandwi", "Chutama", "Kisongoni", "Kilindi", "Kilimani", "Uvivini", "Kidombo", "Bwereu", "Kigomani"],
    "Kaskazini Unguja|Kaskazini B": ["Misufini", "Makoba", "Mangapwani", "Fujoni", "Kiomba Mvua", "Donge  Mchangani", "Mkadini", "Zingwe Zingwe", "Kitope", "Mahonda", "Mnyimbi", "Donge Mtambile", "Kinduni", "Donge Karange", "Donge Mbiji", "Donge Kipange", "Donge Vijibweni", "Upenja", "Kiwengwa", "Pangeni", "Kilombero", "Mgambo", "Muwanda", "Matetema", "Kidanzini", "Mbaleni", "Mafufuni", "Mkataleni", "Njia ya Mtoni"],
    "Kusini Unguja|Kati": ["Dunga Bweni", "Ubago", "Kidimni", "Machui", "Kiboje Muembeshauri", "Miwani", "Kiboje Mkwajuni", "Ghana", "Koani", "Mgeni Haji", "Uzini", "Mitakawani", "Tunduni", "Bambi", "Pagali", "Umbuji", "Mchangani", "Dunga Kiembeni", "Ndijani Mseweni", "Jendele", "Chwaka", "Marumbi", "Uroa", "Pongwe", "Jumbi", "Tunguu", "Binguni", "Cheju", "Bungi", "Unguja Ukuu Kaepwani", "Kikungwi", "Uzi", "Ng'ambwa", "Charawe", "Ukongoroni", "Michamvi", "Mpapa", "Unguja Ukuu Kaebona", "Ndijani Muembe Punda", "Tindini"],
    "Kusini Unguja|Kusini": ["Nganani", "Kijini", "Mzuri", "Kajengwa", "Jambiani Kikadini", "Mtende", "Kibuteni", "Kizimkazi Dimbani", "Kizimkazi Mkunguni", "Muyuni A", "Muyuni B", "Muyuni C", "Pete", "Muungoni", "Paje", "Jambiani Kibigija", "Bwejuu", "Kitogani", "Kiongoni", "Tasani", "Dongwe"],
    "Mjini Magharibi|Magharibi": ["Mwera", "Mtoni", "Bububu", "Chuini", "Kama", "Mfenesini", "Mwakaje", "Fuoni Kibondeni", "Kianga", "Dole", "Kizimbani", "Mbuzini", "Bumbwisudi", "Maungani", "Shakani", "Kiembesamaki", "Chukwani", "Fumba", "Bweleo", "Dimani", "Kombeni", "Mwanakwerekwe", "Mtopepo", "Magogoni", "Mtoni Kidatu", "Mwanyanya", "Fuoni Kijito Upele", "Tomondo", "Welezo", "Mtufaani", "Sharifumsa", "Kibweni", "Kihinani", "Mombasa", "Kisauni", "Melinne", "Pangawe", "Kinuni", "Nyamanzi"],
    "Mjini Magharibi|Mjini": ["Shangani", "Mkunazini", "Kiponda", "Malindi", "Mchangani", "Mlandege", "Mwembeladu", "Gulioni", "Makadara", "Shaurimoyo", "Mwembe Makumbi", "Chumbuni", "Kwamtipura", "Kilimahewa Juu", "Amani", "Nyerere", "Sebleni", "Magomeni", "Mpendae", "Urusi", "Kilimani", "Miembeni", "Kikwajuni Juu", "Kikwajuni Bondeni", "Kisima Majongoo", "Vikokotoni", "Muembetanga", "Muembeshauri", "Rahaleo", "Kwaalimsha", "Mikunguni", "Mkele", "Muungano", "Sogea", "Jang'ombe", "Kidongo Chekundu", "Matarumbeta", "Kwahani", "Kwaalinatu", "Karakana", "Kilimahewa Bondeni", "Kwa Wazee", "Migombani", "Meya", "Kisiwandui"],
    "Kaskazini Pemba|Wete": ["Kipangani", "Mtambwe Kaskazini", "Fundo", "Mchanga Mdogo", "Kambini", "Kojani", "Ole", "Kangagani", "Kiuyu Minungwini", "Piki", "Kisiwani", "Gando", "Ukunjwi", "Pandani", "Shengejuu", "Bopwe", "Utaani", "Mtambwe Kusini", "Selem", "Kinyikani", "Chwale", "Maziwani", "Mpambani", "Mjini Ole", "Kiuyu Kigongoni", "Mzambarauni Takao", "Junguni", "Kiungoni", "Pembeni", "Kizimbani", "Limbani", "Jadida"],
    "Kaskazini Pemba|Micheweni": ["Micheweni", "Msuka Mashariki", "Kinowe", "Tumbe Mashariki", "Mgogoni", "Shumba Viamboni", "Finya", "Konde", "Wingwi Mapofu", "Kiuyu Mbuyuni", "Makangale", "Wingwi Njuguni", "Shumba Mjini", "Majenzi", "Mjini Wingwi", "Msuka Magharibi", "Chimba", "Tumbe Magharibi", "Sizini", "Kinyasini", "Mihogoni", "Kifundi", "Maziwa Ng'ombe", "Tondooni", "Mtemani", "Wingwi Mjananza", "Mlindo"],
    "Kusini Pemba|Chake Chake": ["Chanjaani", "Wawi", "Pujini", "Ziwani", "Ndagoni", "Kwale", "Vitongoji", "Ng'ambwa", "Shungi", "Chonga", "Mgelema", "Kilindi", "Tibirinzi", "Chachani", "Wara", "Mvumoni", "Matale", "Wesha", "Uwandani", "Madungu", "Mgogoni", "Dodo", "Mbuzini", "Michungwani", "Kibokoni", "Kichungwani", "Msingini", "Mkoroshoni", "Mfikiwa"],
    "Kusini Pemba|Mkoani": ["Ng'ombeni", "Makombeni", "Makoongwe", "Shidi", "Mkanyageni", "Michenzani", "Chokocho", "Kisiwa Panza", "Kangani", "Kengeja", "Muambe", "Kiwani", "Mtambile", "Mizingani", "Ngwachani", "Chambani", "Wambaa", "Mbuguani", "Uweleni", "Mtangani", "Ukutini", "Chumbageni", "Mbuyuni", "Stahabu", "Kuukuu", "Mjimbini", "Shamiani", "Jombwe", "Kendwa", "Minazini", "Mgagadu", "Mkungu", "Changaweni"],
  };
  late final List<String> regions = regionDistricts.keys.toList();

  Future<String> _persistPickedImage(XFile image) async {
    final directory=await getApplicationDocumentsDirectory();
    final extension=image.path.contains('.') ? image.path.split('.').last : 'jpg';
    final filename='sokotena_\u0024{DateTime.now().microsecondsSinceEpoch}.$extension';
    return (await File(image.path).copy('\u0024{directory.path}/$filename')).path;
  }

  int get cartCount => cart.values.fold(0,(a,b)=>a+b);
  List<Product> get shown {
    final tokens = search.toLowerCase().split(RegExp(r'\s+'))
      .where((token) => token.isNotEmpty && !const {'in','at','near','the','a','an'}.contains(token))
      .toList();
    return myProducts.where((p) {
      final searchable = '${p.name} ${p.description} ${p.category} ${p.location}'.toLowerCase();
      return (category == 0 || p.category == cats[category]) &&
        tokens.every((token) => searchable.contains(token));
    }).toList();
  }
  int priceOf(Product p) => int.parse(p.price.replaceAll(',',''));
  int get total => myProducts.fold(0,(sum,p)=>sum+priceOf(p)*(cart[p.id]??0));
  String money(int n) => formatMoney(n);

  void add(Product p) => setState(()=>cart[p.id]=(cart[p.id]??0)+1);
  void changeQty(Product p,int delta) => setState(() {
    final next=(cart[p.id]??0)+delta;
    if(next<=0) { cart.remove(p.id); } else { cart[p.id]=next; }
  });

  Widget _staffDashboard(String role) => Column(children:[
    _header(),
    Expanded(child:ListView(padding:const EdgeInsets.all(20),children:[
      Row(children:[
        CircleAvatar(radius:25,backgroundColor:const Color(0xFFE0EFE4),child:Icon(
          role=='owner'?Icons.workspace_premium:role=='admin'?Icons.admin_panel_settings:Icons.support_agent,
          color:green,size:28)),
        const SizedBox(width:12),
        Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          Text(role=='owner'?'Owner Control Center':role=='admin'?'Administrator Dashboard':'Customer Support Desk',
            style:const TextStyle(fontSize:20,fontWeight:FontWeight.w900,color:ink)),
          Text('SokoLink • ${role.toUpperCase()}',style:const TextStyle(fontSize:12,color:Colors.black54)),
        ])),
      ]),
      const SizedBox(height:20),
      FilledButton.tonalIcon(
        onPressed: _showNotifications,
        icon: Badge(
          isLabelVisible: _unreadNotifications > 0,
          label: Text(_unreadNotifications > 99 ? '99+' : '$_unreadNotifications'),
          child: const Icon(Icons.notifications_active_outlined),
        ),
        label: Text(tr('Open notifications inbox')),
      ),
      const SizedBox(height:10),
      if(role=='owner') ...[
        FilledButton.icon(onPressed:_showOwnerTeamPanel,icon:const Icon(Icons.manage_accounts),label:Text(tr('Manage administrators & support team'))),
        const SizedBox(height:10),
      ],
      if(role=='owner'||role=='admin'||role=='support') ...[
        FilledButton.icon(onPressed:()=>Navigator.of(context).push(MaterialPageRoute<void>(builder:(_) => const MarketplaceReportsPage())),icon:const Icon(Icons.flag_outlined),label:const Text('Marketplace safety reports')),
        const SizedBox(height:10),
      ],
      if(role=='owner'||role=='admin') ...[
        FilledButton.icon(onPressed:()=>Navigator.of(context).push(MaterialPageRoute<void>(builder:(_) => const VerifiedSellersAdminPage())),icon:const Icon(Icons.verified_user_outlined),label:const Text('Verify sellers after identity review')),
        const SizedBox(height:10),
        FilledButton.icon(onPressed:_showAdminFeedbackPanel,icon:const Icon(Icons.feedback_outlined),label:Text(tr('Customer complaints & suggestions'))),
        const SizedBox(height:10),
        FilledButton.icon(onPressed:_showAdminSellerApplicationsPanel,icon:const Icon(Icons.verified_user_outlined),label:Text(tr('Approve seller applications'))),
        const SizedBox(height:10),
        FilledButton.icon(onPressed:_showAdminOrdersPanel,icon:const Icon(Icons.receipt_long),label:Text(tr('Manage orders & sales'))),
        const SizedBox(height:10),
        if(role=='owner') OutlinedButton.icon(onPressed:_showAdminCommissionPanel,icon:const Icon(Icons.account_balance_wallet),label:Text(tr('Owner: approve 5% seller commission collection'))),
        const SizedBox(height:8),
        if(role=='owner') OutlinedButton.icon(onPressed:_showSuperSellerReviewPanel,icon:const Icon(Icons.workspace_premium),label:Text(tr('Owner: review Super Seller payments'))),
      ],
      if(role=='support') ...[
        FilledButton.icon(onPressed:_showAdminFeedbackPanel,icon:const Icon(Icons.support_agent),label:Text(tr('Open customer complaints inbox'))),
        const SizedBox(height:8),
        const Text('You can read reports, reply to customers, and update case status. Payment, order, seller approval, and team settings are not available to this role.',
          style:TextStyle(fontSize:13,color:Colors.black54)),
      ],
      const SizedBox(height:24),
      OutlinedButton.icon(
        onPressed: _isSigningOut ? null : _signOut,
        icon: _isSigningOut
            ? const SizedBox(width:18,height:18,child:CircularProgressIndicator(strokeWidth:2))
            : const Icon(Icons.logout),
        label: Text(_isSigningOut ? 'Signing out…' : 'Sign out'),
      ),
    ])),
  ]);

  @override
  Widget build(BuildContext context) => FutureBuilder<String>(
    future:_roleFuture ??= _currentUserRole(),
    builder:(context,roleSnapshot){
      final role=roleSnapshot.data??'customer';
      final staff=['owner','admin','support'].contains(role);
      if(supabaseReady && Supabase.instance.client.auth.currentUser!=null &&
          roleSnapshot.connectionState==ConnectionState.waiting) {
        return const Scaffold(body:Center(child:CircularProgressIndicator()));
      }
      return Directionality(
        textDirection: appLanguage == 'ar' ? TextDirection.rtl : TextDirection.ltr,
        child: Scaffold(
        body:Stack(children:[
          Positioned.fill(child:AnimatedMarketBackdrop(style:backgroundStyle)),
          SafeArea(child:staff ? _staffDashboard(role) :
            tab==0 ? _shop() : tab==1 ? _saved() : tab==2 ? _cart() : tab==3 ? _orders() : _account()),
        ]),
        bottomNavigationBar:staff ? null : SafeArea(top:false,bottom:true,child:NavigationBar(
          selectedIndex:tab,backgroundColor:Colors.white,
          onDestinationSelected:(i)=>setState(()=>tab=i),
          destinations:[
            NavigationDestination(icon:const Icon(Icons.storefront_outlined),selectedIcon:const Icon(Icons.storefront),label:tr('Shop')),
            NavigationDestination(icon:const Icon(Icons.favorite_border),selectedIcon:const Icon(Icons.favorite),label:tr('Saved')),
            NavigationDestination(icon:Badge(label:Text('$cartCount'),isLabelVisible:cartCount>0,child:const Icon(Icons.shopping_bag_outlined)),label:tr('Cart')),
            NavigationDestination(icon:const Icon(Icons.receipt_long_outlined),label:tr('Orders')),
            NavigationDestination(icon:const Icon(Icons.person_outline),label:tr('Account')),
          ],
        )),
      ));
    },
  );

  Widget _header() => Padding(
    padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
    child: Row(children: [
      Container(
        width: 64, height: 52,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFE6EDE8)),
          boxShadow: [BoxShadow(color: ink.withOpacity(.10), blurRadius: 8, offset: const Offset(0, 3))],
        ),
        clipBehavior: Clip.antiAlias,
        child: const Center(
          child: SokoLinkLogo(size: 62),
        ),
      ),
      const SizedBox(width: 11),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('SokoLink', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: ink)),
        Text(tr('Your market. Your choice.'), style: const TextStyle(fontSize: 11, color: Colors.black54)),
      ])),
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: const Color(0xFFD8E2EF))),
        child: const Row(mainAxisSize: MainAxisSize.min, children: [
          Text('🇹🇿', style: TextStyle(fontSize: 17)),
          SizedBox(width: 6),
          Text('Tanzania', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w900, color: green)),
        ]),
      ),
      const SizedBox(width: 4),
      IconButton(
        tooltip: 'Notifications',
        onPressed: _showNotifications,
        icon: Badge(
          isLabelVisible: _unreadNotifications > 0,
          label: Text(_unreadNotifications > 99 ? '99+' : '$_unreadNotifications'),
          child: const Icon(Icons.notifications_none_rounded, color: ink, size: 25),
        ),
      ),
    ]),
  );

  Future<void> _saveCurrentSearch() async {
    if (!supabaseReady) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Search alerts are temporarily unavailable.')));
      return;
    }
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) {
      await _emailSignIn();
      if (!mounted || Supabase.instance.client.auth.currentUser == null) return;
    }
    final currentUser = Supabase.instance.client.auth.currentUser;
    if (currentUser == null) return;
    final rawQuery = search.trim();
    final locationMatch = RegExp(r'\b(?:in|at|near)\s+(.+)$', caseSensitive: false).firstMatch(rawQuery);
    final query = locationMatch == null ? rawQuery : rawQuery.substring(0, locationMatch.start).trim();
    final searchLocation = locationMatch?.group(1)?.trim();
    final selectedCategory = category > 0 && category < cats.length ? cats[category] : null;
    if (query.isEmpty && selectedCategory == null && (searchLocation == null || searchLocation.isEmpty)) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Enter a search term, location or choose a category before saving.')));
      return;
    }
    try {
      await Supabase.instance.client.from('saved_searches').insert({
        'user_id': currentUser.id,
        'query_text': query,
        'category': selectedCategory,
        'location': searchLocation,
        'country_code': 'TZ',
      });
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Search saved. We will notify you when a matching listing is published.')));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Could not save this search. It may already exist or the service is unavailable.')));
    }
  }

  Future<void> _shareProduct(Product p) async {
    if (p.id.isEmpty || p.id.startsWith('user-')) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Only online listings can be shared with a product link.')));
      return;
    }
    final remote = p.imageUrls.isNotEmpty ? p.imageUrls : (p.imageUrl == null ? <String>[] : [p.imageUrl!]);
    final local = p.imagePaths.isNotEmpty ? p.imagePaths : (p.imagePath == null ? <String>[] : [p.imagePath!]);
    final link = 'sokolink://product/${p.id}';
    final imageLine = remote.isNotEmpty ? '\nPhoto: ${remote.first}' : '';
    final text = '${p.name}\nTZS ${money(priceOf(p))} • ${p.location}\n${p.description}\nOpen in SokoLink: $link$imageLine';
    final files = <XFile>[];
    try {
      if (local.isNotEmpty && await File(local.first).exists()) {
        files.add(XFile(local.first));
      } else if (remote.isNotEmpty) {
        final client = HttpClient()..connectionTimeout = const Duration(seconds: 10);
        try {
          final request = await client.getUrl(Uri.parse(remote.first)).timeout(const Duration(seconds: 12));
          final response = await request.close().timeout(const Duration(seconds: 15));
          if (response.statusCode == 200) {
            final bytes = await response.fold<List<int>>(<int>[], (a, b) => a..addAll(b));
            final dir = await getTemporaryDirectory();
            final file = File('${dir.path}/sokolink-share-${DateTime.now().microsecondsSinceEpoch}.jpg');
            await file.writeAsBytes(bytes, flush: true);
            files.add(XFile(file.path));
          }
        } finally { client.close(force: true); }
      }
    } catch (e) {
      debugPrint('SokoLink share image unavailable: $e');
    }
    await SharePlus.instance.share(ShareParams(
      title: 'SokoLink • ${p.name}',
      text: text,
      files: files.isEmpty ? null : files,
    ));
  }

  Widget _shop() => CustomScrollView(slivers:[
    SliverToBoxAdapter(child:_header()),
    SliverToBoxAdapter(child:MarketplacePromoBanner(language:appLanguage,onTap:(index)=>_handlePromoAction(index))),
    SliverToBoxAdapter(child:Padding(padding:const EdgeInsets.fromLTRB(20,4,20,16),child:Row(children:[
      Expanded(child:TextField(onChanged:(v)=>setState(()=>search=v),
        decoration:InputDecoration(hintText:tr('Search products...'),prefixIcon:const Icon(Icons.search,color:green),filled:true,fillColor:Colors.white,border:OutlineInputBorder(borderRadius:BorderRadius.circular(16),borderSide:BorderSide.none)))),
      const SizedBox(width:6),
      IconButton(tooltip:'Save this search and get alerts',onPressed:_saveCurrentSearch,icon:const Icon(Icons.notifications_active_outlined,color:green)),
    ]))),
    SliverToBoxAdapter(child:AnimatedWelcomeMarketplaceHero(onTap:()=>_handlePromoAction(0))),
    SliverToBoxAdapter(child:SizedBox(height:76,child:ListView.separated(padding:const EdgeInsets.fromLTRB(20,18,20,4),scrollDirection:Axis.horizontal,itemCount:cats.length,
      separatorBuilder:(_,__)=>const SizedBox(width:9),itemBuilder:(c,i)=>ChoiceChip(label:Text(cats[i]),selected:category==i,onSelected:(_)=>setState(()=>category=i),
      selectedColor:green,backgroundColor:Colors.white,labelStyle:TextStyle(color:category==i?Colors.white:ink,fontWeight:FontWeight.w600),side:BorderSide.none)))),
    SliverToBoxAdapter(child:Padding(padding:const EdgeInsets.fromLTRB(20,18,20,12),child:Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[
      const Text('Popular near you',style:TextStyle(fontSize:20,fontWeight:FontWeight.w800,color:ink)),Text('${shown.length} items',style:const TextStyle(color:Colors.black54))]))),
    SliverPadding(padding:const EdgeInsets.fromLTRB(16,0,16,8),sliver:SliverGrid(delegate:SliverChildBuilderDelegate((c,i)=>_card(shown[i]),childCount:shown.length),
      gridDelegate:const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount:2,mainAxisSpacing:12,crossAxisSpacing:12,childAspectRatio:.73))),
    if (supabaseReady && hasMoreProducts)
      SliverToBoxAdapter(child:Padding(padding:const EdgeInsets.fromLTRB(20,8,20,28),child:Center(child:OutlinedButton.icon(
        onPressed:loadingMoreProducts?null:()=>_loadOnlineProducts(loadMore:true),
        icon:loadingMoreProducts?const SizedBox(width:16,height:16,child:CircularProgressIndicator(strokeWidth:2)):const Icon(Icons.expand_more),
        label:Text(loadingMoreProducts?'Loading...':'Load more products')))))
  ]);

  Widget _productVisual(Product p) {
    final local=p.imagePaths.isNotEmpty?p.imagePaths:(p.imagePath==null?<String>[]:[p.imagePath!]);
    final remote=p.imageUrls.isNotEmpty?p.imageUrls:(p.imageUrl==null?<String>[]:[p.imageUrl!]);
    if(local.isNotEmpty && File(local.first).existsSync()) return ClipRRect(borderRadius:BorderRadius.circular(14),child:Image.file(File(local.first),width:double.infinity,height:double.infinity,fit:BoxFit.cover));
    if(remote.isNotEmpty) return ClipRRect(borderRadius:BorderRadius.circular(14),child:Image.network(remote.first,width:double.infinity,height:double.infinity,fit:BoxFit.cover,errorBuilder:(_,__,___)=>const Center(child:Icon(Icons.broken_image_outlined,size:44))));
    return const Center(child:Icon(Icons.image_not_supported_outlined,size:48,color:Colors.black38));
  }

  Widget _card(Product p) => InkWell(onTap:()=>_details(p),borderRadius:BorderRadius.circular(18),child:Container(
    decoration:BoxDecoration(color:Colors.white,borderRadius:BorderRadius.circular(18),boxShadow:[BoxShadow(color:Colors.black.withOpacity(.035),blurRadius:12,offset:const Offset(0,4))]),
    child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Expanded(child:Stack(children:[
        Container(width:double.infinity,decoration:const BoxDecoration(color:Color(0xFFF0F5FC),borderRadius:BorderRadius.vertical(top:Radius.circular(18))),
          child:_productVisual(p)),
        Positioned(left:8,bottom:8,child:Container(
          padding:const EdgeInsets.symmetric(horizontal:9,vertical:5),
          decoration:BoxDecoration(color:Colors.black.withOpacity(.72),borderRadius:BorderRadius.circular(20)),
          child:Text('${p.imagePaths.length+p.imageUrls.length==0?1:p.imagePaths.length+p.imageUrls.length} ${p.imagePaths.length+p.imageUrls.length==1?'photo':'photos'}',
            style:const TextStyle(color:Colors.white,fontSize:10,fontWeight:FontWeight.w700)))),
        if(p.videoUrl!=null && p.videoUrl!.isNotEmpty)
          Positioned(left:8,top:8,child:Container(padding:const EdgeInsets.symmetric(horizontal:8,vertical:5),
            decoration:BoxDecoration(color:green,borderRadius:BorderRadius.circular(20)),
            child:const Row(mainAxisSize:MainAxisSize.min,children:[Icon(Icons.videocam,size:13,color:Colors.white),SizedBox(width:3),Text('Video',style:TextStyle(color:Colors.white,fontSize:10,fontWeight:FontWeight.w700))]))),
        Positioned(right:5,top:5,child:IconButton(onPressed:()=>setState(()=>saved.contains(p.id)?saved.remove(p.id):saved.add(p.id)),
          icon:Icon(saved.contains(p.id)?Icons.favorite:Icons.favorite_border,color:saved.contains(p.id)?Colors.red:ink)))
      ])),
      Padding(padding:const EdgeInsets.fromLTRB(11,10,11,11),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Text(p.name,maxLines:1,overflow:TextOverflow.ellipsis,style:const TextStyle(fontWeight:FontWeight.w700,fontSize:13,color:ink)),
        Row(children:[const Icon(Icons.location_on_outlined,size:12,color:Colors.black45),Text(p.location,style:const TextStyle(fontSize:10,color:Colors.black54))]),
        const SizedBox(height:8),Row(children:[Expanded(child:Text('$currencyCode ${money(priceOf(p))}',style:const TextStyle(fontWeight:FontWeight.w900,color:green,fontSize:13))),
          InkWell(onTap:()=>add(p),borderRadius:BorderRadius.circular(10),child:Container(padding:const EdgeInsets.all(7),decoration:BoxDecoration(color:green,borderRadius:BorderRadius.circular(10)),child:const Icon(Icons.add,color:Colors.white,size:17)))])
      ]))
    ])));

  Widget _sellerInboxEntry(Product p) => FutureBuilder<Map<String, dynamic>?>(
    future: () async {
      if (!supabaseReady || p.id.isEmpty || p.id.startsWith('user-')) return null;
      return Supabase.instance.client.from('products').select('seller_id').eq('id', p.id).maybeSingle();
    }(),
    builder: (context, snapshot) {
      final currentUser = Supabase.instance.client.auth.currentUser;
      if (!supabaseReady || currentUser == null || snapshot.data?['seller_id'] != currentUser.id) {
        return const SizedBox.shrink();
      }
      return SizedBox(
        width: double.infinity,
        child: OutlinedButton.icon(
          icon: const Icon(Icons.inbox_outlined),
          label: const Text('Open seller message inbox'),
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => const SellerInboxPage()),
          ),
        ),
      );
    },
  );

  Widget _sellerRatingSection(Product p) => FutureBuilder<Map<String,dynamic>?>(
    future: () async {
      if (!supabaseReady || p.id.isEmpty || p.id.startsWith('user-')) return null;
      final product = await Supabase.instance.client.from('products').select('seller_id').eq('id',p.id).maybeSingle();
      if (product == null) return null;
      final sellerId = product['seller_id'];
      final profile = await Supabase.instance.client.from('seller_public_profiles').select('full_name').eq('id',sellerId).maybeSingle();
      final rating = await Supabase.instance.client.from('seller_rating_summary').select('average_stars,rating_count').eq('seller_id',sellerId).maybeSingle();
      final badge = await Supabase.instance.client.from('seller_verified_badges').select('seller_id').eq('seller_id',sellerId).maybeSingle();
      return <String,dynamic>{
        'seller_name': profile?['full_name'] ?? 'SokoLink seller',
        'average_stars': rating?['average_stars'],
        'rating_count': rating?['rating_count'] ?? 0,
        'is_verified': badge != null,
        'seller_id': sellerId,
      };
    }(),
    builder:(context,snapshot) {
      if (!supabaseReady || p.id.isEmpty || p.id.startsWith('user-')) return const SizedBox.shrink();
      if (snapshot.connectionState != ConnectionState.done) return const Padding(
        padding: EdgeInsets.symmetric(vertical: 8),
        child: LinearProgressIndicator(),
      );
      if (snapshot.hasError) return const Text('Seller rating is temporarily unavailable.');
      final rating=snapshot.data;
      final average=(rating?['average_stars'] as num?)?.toDouble() ?? 0;
      final count=(rating?['rating_count'] as num?)?.toInt() ?? 0;
      return Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Row(children:[
          const Icon(Icons.storefront_outlined,color:green),
          const SizedBox(width:8),
          Expanded(child:Text('Seller: ${rating?['seller_name'] ?? 'SokoLink seller'}',
            style:const TextStyle(fontWeight:FontWeight.w700))),
        ]),
        Row(children:[
          const Icon(Icons.verified_user_outlined,color:green),
          const SizedBox(width:8),
          Text(count==0?'Not rated yet':'${average.toStringAsFixed(1)} / 5  •  $count buyer ratings',
            style:const TextStyle(fontWeight:FontWeight.w700)),
        ]),
        if (rating?['is_verified'] == true)
          const Padding(padding:EdgeInsets.only(top:6),child:Chip(
            avatar:Icon(Icons.verified,color:Colors.white,size:16),
            label:Text('VERIFIED SELLER',style:TextStyle(color:Colors.white,fontWeight:FontWeight.w900,fontSize:10)),
            backgroundColor:Color(0xFF1769E0),
          )),
        if (supabaseReady && Supabase.instance.client.auth.currentUser != null)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => MarketplaceReportDialog.show(context, targetType: 'account', reportedUserId: rating?['seller_id']?.toString()),
              icon: const Icon(Icons.flag_outlined, color: Colors.deepOrange),
              label: const Text('Report seller account'),
            ),
          ),
        if(count>0) Row(children:List.generate(5,(i)=>Icon(i<average.round()?Icons.star:Icons.star_border,color:Colors.amber,size:19))),
        if(supabaseReady && Supabase.instance.client.auth.currentUser!=null)
          Align(alignment:Alignment.centerLeft,child:TextButton.icon(
            onPressed:()=>Navigator.of(context).push(MaterialPageRoute<void>(builder:(_)=>SellerRatingPage(productId:p.id,productName:p.name,languageCode:appLanguage))),
            icon:const Icon(Icons.star_rate_outlined),label:Text(tr('Rate this seller after purchase')))),
      ]);
    });

  Product _productFromRelatedRow(Map<String,dynamic> row) => Product(
    row['id'].toString(), (row['name']??'').toString(), (row['category']??'Other').toString(),
    (row['emoji']??'🛍️').toString(), (row['price_tzs']??0).toString(),
    (row['location']??'').toString(), (row['description']??'').toString(),
    imageUrl:row['image_url'] as String?,
    imageUrls:List<String>.from(row['image_urls']??(row['image_url']==null?[]:[row['image_url']])),
    videoUrl:row['video_url'] as String?, condition:row['condition'] as String?,
  );

  Widget _relatedProductStrip(String title,List<Product> items) {
    if(items.isEmpty)return const SizedBox.shrink();
    return Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Padding(padding:const EdgeInsets.only(top:18,bottom:9),child:Text(title,style:const TextStyle(fontSize:17,fontWeight:FontWeight.w900,color:ink))),
      SizedBox(height:174,child:ListView.separated(scrollDirection:Axis.horizontal,itemCount:items.length,
        separatorBuilder:(_,__)=>const SizedBox(width:10),itemBuilder:(context,index){
          final item=items[index];
          final url=item.imageUrls.isNotEmpty?item.imageUrls.first:item.imageUrl;
          return SizedBox(width:132,child:InkWell(borderRadius:BorderRadius.circular(14),onTap:(){
            Navigator.pop(context);
            Future<void>.delayed(const Duration(milliseconds:180),()=>_details(item));
          },child:Container(decoration:BoxDecoration(color:Colors.white,borderRadius:BorderRadius.circular(14),border:Border.all(color:const Color(0xFFE4EDF4)),boxShadow:[BoxShadow(color:ink.withOpacity(.06),blurRadius:9)]),
            child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
              Expanded(child:Stack(fit:StackFit.expand,children:[
                ClipRRect(borderRadius:const BorderRadius.vertical(top:Radius.circular(14)),child:url==null||url.isEmpty
                  ?const ColoredBox(color:Color(0xFFEAF3F7),child:Center(child:Text('Photo pending',style:TextStyle(fontSize:10,color:Colors.black45))))
                  :Image.network(url,fit:BoxFit.cover,errorBuilder:(_,__,___)=>const ColoredBox(color:Color(0xFFEAF3F7),child:Center(child:Text('Photo unavailable',style:TextStyle(fontSize:9,color:Colors.black45)))))),
                if(item.videoUrl!=null&&item.videoUrl!.isNotEmpty)const Positioned(right:6,top:6,child:CircleAvatar(radius:13,backgroundColor:Colors.black54,child:Icon(Icons.play_arrow,color:Colors.white,size:18))),
              ])),
              Padding(padding:const EdgeInsets.fromLTRB(8,7,8,7),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
                Text(item.name,maxLines:1,overflow:TextOverflow.ellipsis,style:const TextStyle(fontSize:11,fontWeight:FontWeight.w800,color:ink)),
                Text('TZS ${money(priceOf(item))}',maxLines:1,style:const TextStyle(fontSize:10,fontWeight:FontWeight.w900,color:green)),
              ]))
            ]))));
        })),
    ]);
  }

  Widget _relatedProductsSection(Product product) => FutureBuilder<Map<String,dynamic>>(
    future:() async {
      if(!supabaseReady||product.id.isEmpty||product.id.startsWith('user-'))return <String,dynamic>{};
      final client=Supabase.instance.client;
      final current=await client.from('products').select('seller_id').eq('id',product.id).maybeSingle();
      final similarRows=await client.from('products')
        .select('id,name,category,emoji,price_tzs,location,description,image_url,image_urls,video_url,condition')
        .eq('category',product.category).neq('id',product.id).limit(12);
      List<dynamic> sellerRows=[];
      final sellerId=current?['seller_id'];
      if(sellerId!=null) {
        sellerRows=await client.from('products')
          .select('id,name,category,emoji,price_tzs,location,description,image_url,image_urls,video_url,condition')
          .eq('seller_id',sellerId).neq('id',product.id).limit(8);
      }
      return <String,dynamic>{'similar':similarRows,'seller':sellerRows};
    }(),
    builder:(context,snapshot){
      if(!supabaseReady||product.id.startsWith('user-'))return const SizedBox.shrink();
      if(snapshot.connectionState==ConnectionState.waiting)return const Padding(padding:EdgeInsets.symmetric(vertical:18),child:Center(child:SizedBox(width:20,height:20,child:CircularProgressIndicator(strokeWidth:2))));
      if(snapshot.hasError||!snapshot.hasData)return const SizedBox.shrink();
      final data=snapshot.data!;
      final similar=(data['similar'] as List? ?? const []).map((row)=>_productFromRelatedRow(Map<String,dynamic>.from(row as Map))).toList();
      final seller=(data['seller'] as List? ?? const []).map((row)=>_productFromRelatedRow(Map<String,dynamic>.from(row as Map))).toList();
      final videos=similar.where((item)=>item.videoUrl!=null&&item.videoUrl!.isNotEmpty).toList();
      return Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        _relatedProductStrip('More from this seller',seller),
        _relatedProductStrip('Similar products',similar),
        _relatedProductStrip('Related product videos',videos),
        if(seller.isEmpty&&similar.isEmpty)const Padding(padding:EdgeInsets.only(top:12),child:Text('More matching listings will appear as sellers add products.',style:TextStyle(fontSize:12,color:Colors.black54))),
      ]);
    },
  );

  void _details(Product p) {
    if (supabaseReady && Supabase.instance.client.auth.currentUser != null && p.id.isNotEmpty && !p.id.startsWith('user-')) {
      Supabase.instance.client.rpc('record_product_view', params: {'p_product_id': p.id}).catchError((e) {
        debugPrint('SokoLink product view tracking unavailable: $e');
        return false;
      });
    }
    final local=p.imagePaths.isNotEmpty?p.imagePaths:(p.imagePath==null?<String>[]:[p.imagePath!]);
    final remote=p.imageUrls.isNotEmpty?p.imageUrls:(p.imageUrl==null?<String>[]:[p.imageUrl!]);
    final photoCount=local.length+remote.length;
    var currentPhotoIndex=0;
    showModalBottomSheet(context:context,isScrollControlled:true,shape:const RoundedRectangleBorder(borderRadius:BorderRadius.vertical(top:Radius.circular(24))),
      builder:(ctx)=>StatefulBuilder(builder:(ctx,setSheet)=>Padding(padding:const EdgeInsets.all(20),child:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.start,children:[
      if(photoCount>0)
        SizedBox(height:230,child:Stack(children:[
          PageView(
            onPageChanged:(index)=>setSheet(()=>currentPhotoIndex=index),
            children:[
              ...local.map((path)=>ClipRRect(borderRadius:BorderRadius.circular(14),child:Image.file(File(path),fit:BoxFit.cover,width:double.infinity))),
              ...remote.map((url)=>ClipRRect(borderRadius:BorderRadius.circular(14),child:Image.network(url,fit:BoxFit.cover,width:double.infinity,errorBuilder:(_,__,___)=>const Center(child:Icon(Icons.broken_image_outlined,size:45))))),
            ],
          ),
          Positioned(left:10,bottom:10,child:Container(padding:const EdgeInsets.symmetric(horizontal:10,vertical:6),
            decoration:BoxDecoration(color:Colors.black.withOpacity(.72),borderRadius:BorderRadius.circular(20)),
            child:Text('${tr('Photo')} ${(currentPhotoIndex+1).clamp(1,photoCount)} of $photoCount',style:const TextStyle(color:Colors.white,fontWeight:FontWeight.w700,fontSize:12)))),
        ])),
      if(p.videoUrl!=null && p.videoUrl!.isNotEmpty)
        Padding(padding:const EdgeInsets.only(top:8),child:Align(alignment:Alignment.centerLeft,child:Chip(avatar:const Icon(Icons.videocam,color:Colors.white,size:16),label:const Text('Video available',style:TextStyle(color:Colors.white)),backgroundColor:green))),
      
      const SizedBox(height:14),
      Text(p.name,style:const TextStyle(fontSize:22,fontWeight:FontWeight.w800,color:ink)),
      Text('TZS ${money(priceOf(p))} • ${p.location}',style:const TextStyle(color:green,fontWeight:FontWeight.bold)),
      const SizedBox(height:8),
      Text('${tr('Category:')} ${p.category}'),
      Text('${tr('Condition:')} ${p.condition == null ? tr('Not specified') : p.condition}'),
      const SizedBox(height:12),
      Text(p.description.isEmpty ? 'No additional description provided by the seller.' : p.description),
      if(p.videoUrl!=null && p.videoUrl!.isNotEmpty) Padding(padding:const EdgeInsets.only(top:16),child:ProductVideoPlayer(url:p.videoUrl!)),
      const SizedBox(height:14),
      _sellerRatingSection(p),
      _relatedProductsSection(p),
      const SizedBox(height:16),
      Container(width:double.infinity,padding:const EdgeInsets.all(12),decoration:BoxDecoration(color:const Color(0xFFFFF7E6),borderRadius:BorderRadius.circular(12)),child:Text('${tr('SAFETY NOTICE')}: Keep all communication and arrangements inside SokoLink. Do not share phone numbers, email addresses or external links, and do not pay or complete a deal outside the app. This helps protect both buyer and seller.',style:TextStyle(fontSize:12,fontWeight:FontWeight.w600))),
      const SizedBox(height:12),
      if(p.id.isNotEmpty && !p.id.startsWith('user-'))
        SizedBox(width:double.infinity,child:OutlinedButton.icon(
          onPressed:()=>_shareProduct(p),
          icon:const Icon(Icons.share_outlined),
          label:const Text('Share product • WhatsApp and more'),
        )),
      if(supabaseReady && Supabase.instance.client.auth.currentUser != null && p.id.isNotEmpty && !p.id.startsWith('user-'))
        SizedBox(width:double.infinity,child:TextButton.icon(
          onPressed:()=>MarketplaceReportDialog.show(context,targetType:'listing',productId:p.id),
          icon:const Icon(Icons.flag_outlined,color:Colors.deepOrange),
          label:const Text('Report this listing'),
        )),
      if(supabaseReady && Supabase.instance.client.auth.currentUser != null && p.id.isNotEmpty && !p.id.startsWith('user-'))
        SizedBox(width:double.infinity,child:OutlinedButton.icon(
          icon:const Icon(Icons.chat_bubble_outline),
          label:Text(tr('Chat with seller')),
          onPressed:(){
            Navigator.pop(ctx);
            Navigator.of(context).push(MaterialPageRoute<void>(builder:(_)=>ProductChatPage(productId:p.id,productName:p.name)));
          },
        )),
      _sellerInboxEntry(p),
      const SizedBox(height:8),
      SizedBox(width:double.infinity,child:FilledButton(onPressed:(){add(p);Navigator.pop(ctx);ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(tr('Added to cart'))));},child:Text(tr('Add to cart'))))
    ])))));

  }

  Widget _saved() => _simpleList('Saved products',myProducts.where((p)=>saved.contains(p.id)).toList(),'No saved products yet');
  Widget _simpleList(String title,List<Product> list,String empty) => Column(children:[
    _header(),Padding(padding:const EdgeInsets.all(20),child:Align(alignment:Alignment.centerLeft,child:Text(title,style:const TextStyle(fontSize:22,fontWeight:FontWeight.w800,color:ink)))),
    if(list.isEmpty) Expanded(child:Center(child:Text(empty,style:const TextStyle(color:Colors.black54))))
    else Expanded(child:ListView(children:list.map((p)=>ListTile(leading:Text(p.emoji,style:const TextStyle(fontSize:30)),title:Text(p.name),subtitle:Text('${formatTzs(priceOf(p))} • ${p.location}'),trailing:IconButton(icon:const Icon(Icons.add_shopping_cart,color:green),onPressed:()=>add(p)))).toList()))
  ]);

  Widget _cart() => Column(children:[
    _header(),const Padding(padding:EdgeInsets.all(20),child:Align(alignment:Alignment.centerLeft,child:Text('Your cart',style:TextStyle(fontSize:22,fontWeight:FontWeight.w800,color:ink)))),
    if(cart.isEmpty) Expanded(child:Center(child:Text(tr('Your cart is empty')))),
    if(cart.isNotEmpty) Expanded(child:ListView(children:myProducts.where((p)=>cart.containsKey(p.id)).map((p)=>ListTile(
      leading:Text(p.emoji,style:const TextStyle(fontSize:30)),
      title:Text(p.name),
      subtitle:Text('${formatTzs(priceOf(p))} each • Tap to view item and seller details'),
      onTap:()=>_details(p),
      trailing:Row(mainAxisSize:MainAxisSize.min,children:[
        IconButton(tooltip:'View item details',onPressed:()=>_details(p),icon:const Icon(Icons.info_outline,color:green)),
        IconButton(tooltip:'Decrease quantity',onPressed:()=>changeQty(p,-1),icon:const Icon(Icons.remove_circle_outline)),
        Text('${cart[p.id]}'),
        IconButton(tooltip:'Increase quantity',onPressed:()=>changeQty(p,1),icon:const Icon(Icons.add_circle_outline,color:green))
      ]))).toList())),
    if(cart.isNotEmpty) Padding(padding:const EdgeInsets.all(20),child:Column(children:[
      Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[const Text('Subtotal',style:TextStyle(fontSize:16)),Text('TZS ${money(total)}',style:const TextStyle(fontSize:18,fontWeight:FontWeight.w900,color:green))]),
      const SizedBox(height:12),SizedBox(width:double.infinity,child:FilledButton(onPressed:_checkout,child:Text(tr('Continue to checkout'))))
    ]))
  ]);

  void _checkout() {
    if (countryCode=='KE') {
      showDialog(context:context,builder:(ctx)=>AlertDialog(
        title:const Text('Kenya checkout is coming soon'),
        content:const Text('Kenya listings and KES prices are being prepared. Orders, delivery and payment in Kenya will be enabled after the Kenya payment and delivery setup is completed.'),
        actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('OK'))],
      ));
      return;
    }
    final name=TextEditingController(), phone=TextEditingController(), address=TextEditingController(), paymentReference=TextEditingController();
    final form=GlobalKey<FormState>();
    final orderImages=<XFile>[];
    var fulfillmentMethod='delivery';
    var paymentMethod='cash_on_delivery';
    var selectedRegion='Dar es Salaam';
    var selectedDistrict=regionDistricts[selectedRegion]!.first;
    var selectedWard=regionDistrictWards['$selectedRegion|$selectedDistrict']!.first;
    final picker=ImagePicker();
    var submittingOrder=false;
    var submitStatus='Submitting your order...';
    showModalBottomSheet(context:context,isScrollControlled:true,useSafeArea:true,backgroundColor:Colors.white,shape:const RoundedRectangleBorder(borderRadius:BorderRadius.vertical(top:Radius.circular(24))),
      builder:(ctx)=>StatefulBuilder(builder:(ctx,setModalState)=>AnimatedPadding(duration:const Duration(milliseconds:180),curve:Curves.easeOut,padding:EdgeInsets.fromLTRB(20,24,20,MediaQuery.of(ctx).viewInsets.bottom+24),child:Form(key:form,child:SingleChildScrollView(key:const PageStorageKey('sokolink-checkout-scroll'),keyboardDismissBehavior:ScrollViewKeyboardDismissBehavior.onDrag,child:Column(crossAxisAlignment:CrossAxisAlignment.start,mainAxisSize:MainAxisSize.min,children:[
        const Text('Checkout',style:TextStyle(fontSize:24,fontWeight:FontWeight.w900,color:ink)),
        const SizedBox(height:8),Text('Total: $currencyCode ${money(total)}',style:const TextStyle(color:green,fontWeight:FontWeight.bold)),
        const SizedBox(height:16),TextFormField(controller:name,decoration:InputDecoration(labelText:tr('Full name'),border:OutlineInputBorder()),validator:(v)=>v==null||v.trim().isEmpty?tr('Enter your name'):null),
        const SizedBox(height:12),TextFormField(controller:phone,keyboardType:TextInputType.phone,decoration:InputDecoration(labelText:tr('Phone number'),hintText:countryCode=='KE'?'+254...':'+255...',border:const OutlineInputBorder()),validator:(v)=>v==null||v.trim().length<8?tr('Enter a valid phone number'):null),
        const SizedBox(height:16),
        const Text('Delivery option',style:TextStyle(fontSize:16,fontWeight:FontWeight.w800,color:ink)),
        RadioListTile<String>(contentPadding:EdgeInsets.zero,value:'delivery',groupValue:fulfillmentMethod,title:Text(tr('Delivery to my address')),subtitle:Text(tr('Choose your region and district')),onChanged:(v)=>setModalState(()=>fulfillmentMethod=v!)),
        RadioListTile<String>(contentPadding:EdgeInsets.zero,value:'pickup',groupValue:fulfillmentMethod,title:Text(tr('Pickup from seller')),subtitle:Text(tr('I will collect the item myself')),onChanged:(v)=>setModalState(()=>fulfillmentMethod=v!)),
        if(fulfillmentMethod=='delivery') ...[
          const SizedBox(height:8),
          DropdownButtonFormField<String>(value:selectedRegion,isExpanded:true,decoration:InputDecoration(labelText:'Region (Mkoa)'),items:regions.map((v)=>DropdownMenuItem(value:v,child:Text(v))).toList(),onChanged:(v){setModalState(() { selectedRegion=v??regions.first; selectedDistrict=regionDistricts[selectedRegion]!.first; selectedWard=regionDistrictWards['$selectedRegion|$selectedDistrict']!.first; });}),
          const SizedBox(height:12),
          DropdownButtonFormField<String>(value:selectedDistrict,isExpanded:true,decoration:InputDecoration(labelText:'District / Area (Wilaya)'),items:(regionDistricts[selectedRegion]??[]).map((v)=>DropdownMenuItem(value:v,child:Text(v))).toList(),onChanged:(v){setModalState(() { selectedDistrict=v??selectedDistrict; final wards=regionDistrictWards['$selectedRegion|$selectedDistrict']??[]; selectedWard=wards.isNotEmpty?wards.first:''; });}),
          const SizedBox(height:12),
          DropdownButtonFormField<String>(value:selectedWard.isEmpty?null:selectedWard,isExpanded:true,decoration:InputDecoration(labelText:'Ward / Local area (Kata)'),items:(regionDistrictWards['$selectedRegion|$selectedDistrict']??[]).map((v)=>DropdownMenuItem(value:v,child:Text(v))).toList(),onChanged:(v)=>setModalState(()=>selectedWard=v??'')),
          const SizedBox(height:12),
          TextFormField(controller:address,maxLines:2,decoration:InputDecoration(labelText:tr('Street, neighbourhood or landmark (optional)'),hintText:tr('House number, street or nearby landmark'))),
        ] else
          const Padding(padding:EdgeInsets.symmetric(vertical:12),child:Text('No delivery address is needed for pickup.',style:TextStyle(color:Colors.black54))),
        const SizedBox(height:12),
        OutlinedButton.icon(onPressed:() async { final picked=await picker.pickMultiImage(imageQuality:82,maxWidth:1600); if(picked.isNotEmpty) { final saved=await Future.wait(picked.map(_persistPickedImage)); setModalState(() { orderImages.addAll(saved.map((path)=>XFile(path))); }); } },icon:const Icon(Icons.add_photo_alternate_outlined),label:Text('Attach photos (${orderImages.length})')),
        if(orderImages.isNotEmpty) SizedBox(height:86,child:ListView(scrollDirection:Axis.horizontal,children:orderImages.map((x)=>Padding(padding:const EdgeInsets.only(right:8),child:ClipRRect(borderRadius:BorderRadius.circular(10),child:Image.file(File(x.path),width:86,height:86,fit:BoxFit.cover)))).toList())),
        const SizedBox(height:16),
        const Text('Payment method',style:TextStyle(fontSize:16,fontWeight:FontWeight.w800,color:ink)),
        RadioListTile<String>(contentPadding:EdgeInsets.zero,value:'cash_on_delivery',groupValue:paymentMethod,title:Text(tr('Cash on delivery')),subtitle:Text(tr('Pay when you receive or collect your order.')),onChanged:(v)=>setModalState(()=>paymentMethod=v!)),
        RadioListTile<String>(contentPadding:EdgeInsets.zero,value:'nmb_bank',groupValue:paymentMethod,title:Text(tr('NMB Bank transfer')),subtitle:const Text('Account: 24710060884 • Automan Bey Company Limited'),onChanged:(v)=>setModalState(()=>paymentMethod=v!)),
        RadioListTile<String>(contentPadding:EdgeInsets.zero,value:'vodacom_lipa',groupValue:paymentMethod,title:Text(tr('Vodacom Lipa')),subtitle:const Text('Business number: 352261376 • Automan Bey Company Limited'),onChanged:(v)=>setModalState(()=>paymentMethod=v!)),
        RadioListTile<String>(contentPadding:EdgeInsets.zero,value:'mixx_by_yas',groupValue:paymentMethod,title:Text(tr('Mixx by Yas')),subtitle:const Text('Business number: 178504977 • Automan Bey Company Limited'),onChanged:(v)=>setModalState(()=>paymentMethod=v!)),
        if(paymentMethod!='cash_on_delivery') ...[
          const SizedBox(height:8),
          TextFormField(controller:paymentReference,decoration:InputDecoration(labelText:tr('Payment transaction reference (after payment)'),hintText:'Enter transaction ID / reference',border:OutlineInputBorder()),validator:(v)=>paymentMethod!='cash_on_delivery'&&(v==null||v.trim().isEmpty)?'Enter the payment reference after sending payment':null),
          const Padding(padding:EdgeInsets.only(top:6),child:Text('Your payment will be checked by the company. This app does not confirm mobile-money or bank payments automatically yet.',style:TextStyle(fontSize:12,color:Colors.black54))),
        ],
        const SizedBox(height:12),
        SizedBox(width:double.infinity,child:FilledButton(
          style:FilledButton.styleFrom(backgroundColor:green,foregroundColor:Colors.white,minimumSize:const Size.fromHeight(54),disabledBackgroundColor:green,disabledForegroundColor:Colors.white),
          onPressed:submittingOrder?null:(){
            if(!form.currentState!.validate())return;
            if(fulfillmentMethod=='delivery' && selectedWard.isEmpty){ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(tr('Please choose your ward / local area.'))));return;}
            final destination=fulfillmentMethod=='pickup'?'Pickup from seller':'Tanzania, $selectedRegion, $selectedDistrict, $selectedWard${address.text.trim().isEmpty?'':', ${address.text.trim()}'}';
            _submitOrder(ctx,form,name,phone,address,orderImages,destination,paymentMethod,paymentReference.text.trim(),(busy,status)=>setModalState((){submittingOrder=busy;submitStatus=status;}));
          },
          child:submittingOrder?Row(mainAxisAlignment:MainAxisAlignment.center,children:[const SizedBox(width:19,height:19,child:CircularProgressIndicator(strokeWidth:2.2,color:Colors.white)),const SizedBox(width:12),Flexible(child:Text(submitStatus,maxLines:1,overflow:TextOverflow.ellipsis))]):Text(paymentMethod=='cash_on_delivery'?'Place order • Cash on delivery':'Place order • Pay by ${paymentMethod=='nmb_bank'?'NMB Bank':paymentMethod=='vodacom_lipa'?'Vodacom Lipa':'Mixx by Yas'}'),
        ))
      ]))))));
  }

  Future<void> _submitOrder(BuildContext sheetContext, GlobalKey<FormState> form, TextEditingController name, TextEditingController phone, TextEditingController address, List<XFile> orderImages, String deliveryAddress, String paymentMethod, String paymentReference, void Function(bool,String) setOrderBusy) async {
    if (!form.currentState!.validate()) return;
    setOrderBusy(true,'Submitting your order...');
    if (!supabaseReady) {
      final itemSummary = myProducts.where((p)=>cart.containsKey(p.id)).map((p)=>p.name + ' x' + cart[p.id].toString()).join(', ');
      setState(() { orders.insert(0,LocalOrder('ST-' + DateTime.now().millisecondsSinceEpoch.toString(),name.text.trim(),phone.text.trim(),deliveryAddress,itemSummary,money(total),orderImages.map((x)=>x.path).toList())); cart.clear(); tab=3; });
      setOrderBusy(false,'Order saved');
      if (sheetContext.mounted) Navigator.pop(sheetContext);
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(tr('Order saved on this phone only. Online service is not active yet.'))));
      return;
    }
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(tr('Sign in from Account before placing an online order.'))));
      return;
    }
    final selected = myProducts.where((p)=>cart.containsKey(p.id)).toList();
    final uuidPattern = RegExp(r'^[0-9a-fA-F-]{36}');
    if (selected.isEmpty || selected.any((p)=>p.id.length != 36 || !uuidPattern.hasMatch(p.id))) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(tr('Please choose products published in the online marketplace.'))));
      return;
    }
    try {
      // The database creates the order and its items atomically.
      // A later photo-upload problem must not make the customer retry
      // and accidentally create a duplicate order.
      final orderId = await Supabase.instance.client.rpc('place_marketplace_order',params:{
        'p_customer_name':name.text.trim(),
        'p_customer_phone':phone.text.trim(),
        'p_delivery_address':deliveryAddress,
        'p_payment_method':paymentMethod,
        'p_payment_reference':paymentReference,
        'p_items':selected.map((p)=>{'product_id':p.id,'quantity':cart[p.id]}).toList()
      });
      setOrderBusy(true,'Generating your order reference...');
      // Read the persisted order number directly first. This uses the
      // customer's existing "read own orders" RLS policy and avoids making
      // successful order creation depend on an optional helper RPC.
      String orderNumber = '';
      try {
        final orderRow = await Supabase.instance.client
            .from('orders')
            .select('order_number')
            .eq('id', orderId.toString())
            .maybeSingle();
        orderNumber = orderRow?['order_number']?.toString() ?? '';
      } catch (readError) {
        debugPrint('SokoLink direct order number lookup failed: $readError');
      }
      // Keep compatibility with databases where the helper RPC is available.
      if (orderNumber.isEmpty) {
        try {
          final orderNumberResult = await Supabase.instance.client.rpc(
            'get_my_order_number',
            params: {'p_order_id': orderId.toString()},
          );
          orderNumber = orderNumberResult?.toString() ?? '';
        } catch (rpcError) {
          debugPrint('SokoLink order number RPC fallback failed: $rpcError');
        }
      }
      if (orderNumber.isEmpty || orderNumber == 'null') {
        throw Exception('Order was created, but its saved reference number could not be read. Check My Orders before trying again.');
      }

      var photosUploaded = true;
      if(orderImages.isNotEmpty) setOrderBusy(true,'Uploading attached photos...');
      for (final photo in orderImages) {
        try {
          final ext = photo.path.split('.').last.toLowerCase();
          final objectPath = user.id + '/' + orderId.toString() + '/' + DateTime.now().microsecondsSinceEpoch.toString() + '.' + ext;
          await Supabase.instance.client.storage.from('sokotena-order-photos').uploadBinary(objectPath,await File(photo.path).readAsBytes());
        } catch (photoError) {
          photosUploaded = false;
          debugPrint('SokoLink order photo upload failed: $photoError');
        }
      }

      final itemSummary = selected.map((p)=>p.name + ' x' + cart[p.id].toString()).join(', ');
      setOrderBusy(true,'Finishing your order...');
      setState(() { orders.insert(0,LocalOrder(orderNumber,name.text.trim(),phone.text.trim(),deliveryAddress,itemSummary,money(total),orderImages.map((x)=>x.path).toList(),online:true)); cart.clear(); tab=3; });
      await _loadOnlineOrders();
      if (sheetContext.mounted) Navigator.pop(sheetContext);
      if (mounted) {
        await showDialog<void>(
          context: context,
          barrierDismissible: false,
          builder: (dialogContext) => AlertDialog(
            title: Text(tr('Order confirmed')),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(tr('Your order reference code is:')),
                const SizedBox(height: 12),
                SelectableText(orderNumber, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: green)),
                if (!photosUploaded) ...[
                  const SizedBox(height: 12),
                  Text(tr('One or more attached photos could not be uploaded.')),
                ],
              ],
            ),
            actions: [TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('OK'))],
          ),
        );
      }
    } catch (e) {
      setOrderBusy(false,'Could not submit order');
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Order could not be submitted: ' + e.toString())));
    }
  }
  Widget _orders() {
    final orderCards = orders.map((order) {
      final photoWidgets = order.imagePaths
          .where((path) => File(path).existsSync())
          .map((path) => ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Image.file(
                  File(path),
                  width: 72,
                  height: 72,
                  fit: BoxFit.cover,
                ),
              ))
          .toList();

      return Card(
        margin: const EdgeInsets.fromLTRB(16, 4, 16, 10),
        child: InkWell(borderRadius: BorderRadius.circular(20), onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => OrderDetailsPage(order: order.details ?? {'order_number': order.number, 'customer_name': order.customer, 'customer_phone': order.phone, 'delivery_address': order.address, 'total_tzs': order.total, 'status': order.status}, translate: tr))), child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                order.number,
                style: const TextStyle(
                  fontWeight: FontWeight.w900,
                  color: green,
                ),
              ),
              Text(order.items),
              const SizedBox(height: 6),
              Text('${formatTzs(order.total)} • Cash on delivery'),
              Text('Delivery: ${order.address}'),
              Text('Contact: ${order.phone}'),
              if (photoWidgets.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: photoWidgets,
                  ),
                ),
              const SizedBox(height: 8),
              Text(
                order.online ? 'COD order — payment due on delivery.' : 'Local draft — not submitted.',
                style: TextStyle(fontSize: 11, color: Colors.deepOrange),
              ),
              if (order.online && order.id != null &&
                  const ['confirmed','preparing','out_for_delivery','completed'].contains(order.status))
                Align(
                  alignment: Alignment.centerRight,
                  child: OutlinedButton.icon(
                    onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
                      builder: (_) => OrderChatPage(orderId: order.id!, orderNumber: order.number),
                    )),
                    icon: const Icon(Icons.chat_bubble_outline),
                    label: Text(tr('Chat about this order')),
                  ),
                ),
            ],
          ),
        )),
      );
    }).toList();

    return Column(
      children: [
        _header(),
        const Padding(
          padding: EdgeInsets.all(20),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Text(
              'My orders',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: ink,
              ),
            ),
          ),
        ),
        if (orders.isEmpty)
          Expanded(
            child: Center(child: Text(tr('No orders yet'))),
          )
        else
          Expanded(
            child: ListView(children: orderCards),
          ),
      ],
    );
  }

  Future<void> _handlePromoAction(int actionIndex) async {
    if (!mounted) return;
    setState(() => tab = 4);
    var user = supabaseReady ? Supabase.instance.client.auth.currentUser : null;
    if (user == null) {
      await _emailSignIn();
      user = supabaseReady ? Supabase.instance.client.auth.currentUser : null;
      if (user == null || !mounted) return;
    }
    if (actionIndex == 0) return;
    final role = await _currentUserRole();
    if (!mounted) return;
    if (role == 'seller') {
      if (actionIndex == 3) {
        await _addProduct();
      } else {
        await _requestSuperSellerMembership();
      }
    } else if (role == 'customer') {
      await _requestSellerAccess();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Open your account to manage seller access and promotional plans.')),
      );
    }
  }

  Future<void> _requestSuperSellerMembership() async {
    final user = Supabase.instance.client.auth.currentUser;
    if (!supabaseReady || user == null) return;
    try {
      final active = await Supabase.instance.client.from('super_seller_memberships')
        .select('plan_code,ends_at').eq('seller_id', user.id).eq('status', 'active')
        .gt('ends_at', DateTime.now().toUtc().toIso8601String())
        .order('ends_at', ascending: false).limit(1).maybeSingle();
      if (active != null) {
        if (!mounted) return;
        await showDialog<void>(context: context, builder: (ctx) => AlertDialog(
          title: Text(tr('Super Seller is active')),
          content: Text('Your 5% commission waiver and featured placement are active until ${active['ends_at']}.'),
          actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: Text(tr('Close')))],
        ));
        return;
      }
      final pending = await Supabase.instance.client.from('super_seller_memberships')
        .select('id').eq('seller_id', user.id).eq('status', 'pending_review').limit(1).maybeSingle();
      if (pending != null) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Your Super Seller payment is awaiting owner review.')));
        return;
      }
    } catch (e) {
      debugPrint('Super Seller status check failed: $e');
    }
    String plan = 'super_6_months';
    String paymentMethod = 'nmb_bank';
    final reference = TextEditingController();
    final form = GlobalKey<FormState>();
    bool busy = false;
    await showDialog<void>(context: context, builder: (ctx) => StatefulBuilder(
      builder: (ctx, setDialog) => AlertDialog(
        title: Text(tr('Join Super Seller')),
        content: Form(key: form, child: SingleChildScrollView(child: Column(
          mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Your 5% platform commission is waived only after the company verifies and approves your payment.'),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              value: plan, decoration: InputDecoration(labelText: 'Membership plan'),
              items: const [
                DropdownMenuItem(value: 'super_6_months', child: Text('6 months • TZS 250,000')),
                DropdownMenuItem(value: 'super_12_months', child: Text('12 months • TZS 400,000')),
              ],
              onChanged: busy ? null : (v) => setDialog(() => plan = v ?? 'super_6_months'),
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              value: paymentMethod, decoration: InputDecoration(labelText: 'Payment method'),
              items: [
                DropdownMenuItem(value: 'nmb_bank', child: Text('NMB Bank')),
                DropdownMenuItem(value: 'vodacom_lipa', child: Text(tr('Vodacom Lipa'))),
                DropdownMenuItem(value: 'mixx_by_yas', child: Text(tr('Mixx by Yas'))),
              ],
              onChanged: busy ? null : (v) => setDialog(() => paymentMethod = v ?? 'nmb_bank'),
            ),
            const SizedBox(height: 8),
            if (paymentMethod == 'nmb_bank') const Text('NMB Account: 24710060884 • Automan Bey Company Limited', style: TextStyle(fontSize: 12)),
            if (paymentMethod == 'vodacom_lipa') const Text('Vodacom Lipa Business Number: 352261376 • Automan Bey Company Limited', style: TextStyle(fontSize: 12)),
            if (paymentMethod == 'mixx_by_yas') const Text('Mixx by Yas Business Number: 178504977 • Automan Bey Company Limited', style: TextStyle(fontSize: 12)),
            const SizedBox(height: 10),
            TextFormField(controller: reference, decoration: InputDecoration(labelText: 'Payment transaction reference'),
              validator: (v) => v == null || v.trim().length < 3 ? 'Enter the transaction reference after payment' : null),
          ],
        ))),
        actions: [
          TextButton(onPressed: busy ? null : () => Navigator.pop(ctx), child: Text(tr('Cancel'))),
          FilledButton(onPressed: busy ? null : () async {
            if (!form.currentState!.validate()) return;
            setDialog(() => busy = true);
            try {
              await Supabase.instance.client.rpc('request_super_seller_membership', params: {
                'p_plan_code': plan, 'p_payment_method': paymentMethod, 'p_payment_reference': reference.text.trim(),
              });
              if (ctx.mounted) Navigator.pop(ctx);
              if (mounted) ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Payment reference submitted. Membership starts only after owner approval.')),
              );
            } catch (e) {
              setDialog(() => busy = false);
              if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not submit membership request: $e')));
            }
          }, child: Text(busy ? 'Submitting…' : 'Submit payment reference')),
        ],
      ),
    ));
  }

  Future<void> _showSuperSellerReviewPanel() async {
    if (!await _isCurrentUserOwner()) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr('Only the company Owner can approve Super Seller payments.'))));
      return;
    }
    if (!mounted) return;
    Future<List<Map<String, dynamic>>> loadPending() async {
      final rows = await Supabase.instance.client.from('super_seller_memberships')
        .select('id,seller_id,plan_code,amount_tzs,payment_method,payment_reference')
        .eq('status', 'pending_review').order('created_at');
      return List<Map<String, dynamic>>.from(rows);
    }
    var pendingFuture = loadPending();
    await showModalBottomSheet<void>(context: context, isScrollControlled: true, builder: (sheetContext) =>
      StatefulBuilder(builder: (sheetContext, setSheet) => SafeArea(child: SizedBox(
        height: MediaQuery.of(sheetContext).size.height * .82,
        child: Padding(padding: const EdgeInsets.all(16), child: Column(
          crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Super Seller payment reviews', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: ink)),
            const SizedBox(height: 12),
            Expanded(child: FutureBuilder<List<Map<String, dynamic>>>(future: pendingFuture, builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
              if (snapshot.hasError) return Center(child: Text('Could not load requests: ${snapshot.error}'));
              final rows = snapshot.data ?? [];
              if (rows.isEmpty) return const Center(child: Text('No Super Seller payments awaiting review.'));
              return ListView.builder(itemCount: rows.length, itemBuilder: (context, index) {
                final row = rows[index];
                final duration = row['plan_code'] == 'super_12_months' ? '12 months' : '6 months';
                return Card(child: Padding(padding: const EdgeInsets.all(12), child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Seller: ${row['seller_id']}'),
                    Text('$duration • TZS ${money(row['amount_tzs'])}'),
                    Text('Method: ${row['payment_method']}'),
                    SelectableText('Reference: ${row['payment_reference']}'),
                    const SizedBox(height: 8),
                    Row(children: [
                      Expanded(child: OutlinedButton(onPressed: () async {
                        await Supabase.instance.client.rpc('admin_review_super_seller_membership', params: {
                          'p_membership_id': row['id'], 'p_approve': false, 'p_admin_note': 'Payment not verified',
                        });
                        setSheet(() => pendingFuture = loadPending());
                      }, child: const Text('Reject'))),
                      const SizedBox(width: 8),
                      Expanded(child: FilledButton(onPressed: () async {
                        await Supabase.instance.client.rpc('admin_review_super_seller_membership', params: {
                          'p_membership_id': row['id'], 'p_approve': true, 'p_admin_note': null,
                        });
                        setSheet(() => pendingFuture = loadPending());
                      }, child: const Text('Approve & activate'))),
                    ]),
                  ],
                )));
              });
            })),
          ],
        )),
      ))),
    );
  }

  Future<void> _showMyCommissions() async {
    final user = Supabase.instance.client.auth.currentUser;
    if (!supabaseReady || user == null) return;
    try {
      final rows = await Supabase.instance.client
          .from('seller_commissions')
          .select('order_id,gross_item_amount_tzs,commission_rate,commission_amount_tzs,status,created_at')
          .eq('seller_id', user.id)
          .order('created_at', ascending: false);
      int amountFor(String status) => rows
          .where((row) => row['status'] == status)
          .fold<int>(0, (sum, row) =>
              sum + (int.tryParse((row['commission_amount_tzs'] ?? 0).toString()) ?? 0));
      final payable = amountFor('payable');
      final collected = amountFor('collected');
      final reversed = amountFor('reversed');
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(tr('My seller commission')),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(tr('Standard commission: 5% of item value; delivery fees are excluded. Super Seller members are exempt while their approved membership is active. Commission is recorded after order completion; cancelled, returned or refunded orders are reversed.')),
              const SizedBox(height: 16),
              Text('Payable: TZS ${money(payable)}', style: const TextStyle(fontWeight: FontWeight.w800, color: ink)),
              const SizedBox(height: 6),
              Text('Already collected: TZS ${money(collected)}'),
              const SizedBox(height: 6),
              Text('Reversed: TZS ${money(reversed)}'),
              const SizedBox(height: 10),
              Text('Recorded order items: ${rows.length}', style: const TextStyle(color: Colors.black54, fontSize: 12)),
            ],
          ),
          actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: Text(tr('Close')))],
        ),
      );
    } catch (e) {
      debugPrint('SokoLink seller commission summary unavailable: $e');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Commission records are not available yet. Please contact SokoLink support.')),
      );
    }
  }

  Widget _account() => SingleChildScrollView(child: Column(children:[
    _header(),
    Padding(padding:const EdgeInsets.symmetric(horizontal:20,vertical:8),child:SizedBox(width:double.infinity,child:OutlinedButton.icon(onPressed:_testServerConnection,icon:const Icon(Icons.network_check),label:Text(tr('Test server connection'))))),const SizedBox(height:30),const CircleAvatar(radius:38,backgroundColor:Color(0xFFE0EFE4),child:Icon(Icons.person,color:green,size:42)),
    const SizedBox(height:12),Text(tr('Welcome to SokoLink'),style:TextStyle(fontSize:21,fontWeight:FontWeight.w800,color:ink)),
    Padding(padding:const EdgeInsets.all(12),child:Text(!supabaseReady ? 'Online account service is not configured yet.' : Supabase.instance.client.auth.currentUser == null ? 'Sign in with your email address to place orders and manage your account.' : 'Signed in: ${Supabase.instance.client.auth.currentUser!.email ?? ''}',textAlign:TextAlign.center)),
    if (supabaseReady && Supabase.instance.client.auth.currentUser == null)
      Padding(padding:const EdgeInsets.symmetric(horizontal:20),child:SizedBox(width:double.infinity,child:FilledButton.icon(onPressed:_emailSignIn,icon:const Icon(Icons.email_outlined),label:Text(tr('Sign in with email'))))),
    if (supabaseReady && Supabase.instance.client.auth.currentUser != null)
      FutureBuilder<String>(
        future:_currentUserRole(),
        builder:(context,snapshot){
          final role=snapshot.data??'';
          if(role=='customer') return Padding(
            padding:const EdgeInsets.symmetric(horizontal:20,vertical:6),
            child:SizedBox(width:double.infinity,child:FilledButton.icon(
              onPressed:_requestSellerAccess,icon:const Icon(Icons.storefront_outlined),
              label:const Text('Become a seller • Request access'))));
          if(role=='seller') return Column(children:[
            Padding(padding:const EdgeInsets.symmetric(horizontal:20,vertical:6),child:SizedBox(width:double.infinity,child:OutlinedButton.icon(onPressed:_showMyCommissions,icon:const Icon(Icons.percent),label:const Text('My seller commission • 5%')))),
            Padding(padding:const EdgeInsets.symmetric(horizontal:20,vertical:4),child:SizedBox(width:double.infinity,child:FilledButton.icon(onPressed:_requestSuperSellerMembership,icon:const Icon(Icons.workspace_premium),label:const Text('Join Super Seller • from TZS 250,000')))),
          ]);
          if(['admin','owner'].contains(role)) return Padding(padding:const EdgeInsets.symmetric(horizontal:20,vertical:6),child:SizedBox(width:double.infinity,child:OutlinedButton.icon(onPressed:_showMyCommissions,icon:const Icon(Icons.percent),label:Text(tr('Seller commission ledger')))));
          return const SizedBox.shrink();
        },
      ),
    if (supabaseReady && Supabase.instance.client.auth.currentUser != null)
      Padding(
        padding: const EdgeInsets.symmetric(horizontal:20, vertical:4),
        child: OutlinedButton.icon(
          onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const SavedSearchesPage())),
          icon: const Icon(Icons.notifications_active_outlined),
          label: const Text('Manage saved searches'),
        ),
      ),
    if (supabaseReady && Supabase.instance.client.auth.currentUser != null)
      FutureBuilder<String>(
        future: _currentUserRole(),
        builder: (context, snapshot) => snapshot.data == 'seller'
          ? Padding(
              padding: const EdgeInsets.symmetric(horizontal:20, vertical:4),
              child: FilledButton.tonalIcon(
                onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const SellerAnalyticsPage())),
                icon: const Icon(Icons.analytics_outlined),
                label: const Text('Seller performance dashboard'),
              ),
            )
          : const SizedBox.shrink(),
      ),
    if (supabaseReady && Supabase.instance.client.auth.currentUser != null)
      Padding(
        padding: const EdgeInsets.symmetric(horizontal:20),
        child: OutlinedButton.icon(
          onPressed: _isSigningOut ? null : _signOut,
          icon: _isSigningOut
              ? const SizedBox(width:18,height:18,child:CircularProgressIndicator(strokeWidth:2))
              : const Icon(Icons.logout),
          label: Text(_isSigningOut ? 'Signing out…' : tr('Sign out')),
        ),
      ),
    if (supabaseReady && Supabase.instance.client.auth.currentUser != null)
    Padding(padding:const EdgeInsets.fromLTRB(20,18,20,6),child:Align(alignment:Alignment.centerLeft,child:Text(tr('Language'),style:const TextStyle(fontWeight:FontWeight.w800,color:ink)))),
    Padding(padding:const EdgeInsets.symmetric(horizontal:20),child:DropdownButtonFormField<String>(
      value:appLanguage,decoration:InputDecoration(filled:true,fillColor:Colors.white,border:OutlineInputBorder()),
      items:const [DropdownMenuItem(value:'en',child:Text('English')),DropdownMenuItem(value:'sw',child:Text('Kiswahili')),DropdownMenuItem(value:'fr',child:Text('Français')),DropdownMenuItem(value:'ar',child:Text('العربية'))],
      onChanged:(v){if(v!=null)_setLanguage(v);}
    )),
    Padding(padding:const EdgeInsets.fromLTRB(20,18,20,6),child:Align(alignment:Alignment.centerLeft,child:Text(tr('Choose your background'),style:const TextStyle(fontWeight:FontWeight.w800,color:ink)))),
    Padding(padding:const EdgeInsets.symmetric(horizontal:20),child:Wrap(spacing:8,runSpacing:8,children:[
      ChoiceChip(label:Text(tr('Classic Tanzania')),selected:backgroundStyle==0,onSelected:(_)=>_setBackground(0),avatar:const Icon(Icons.flag,color:green)),
      ChoiceChip(label:Text(tr('Green & Blue')),selected:backgroundStyle==1,onSelected:(_)=>_setBackground(1),avatar:const Icon(Icons.palette_outlined,color:flagBlue)),
      ChoiceChip(label:Text(tr('Soft Gradient')),selected:backgroundStyle==2,onSelected:(_)=>_setBackground(2),avatar:const Icon(Icons.gradient,color:gold)),
    ])),
    const ListTile(leading:Icon(Icons.business_outlined,color:green),title:Text('AUTOMAN BEY COMPANY LIMITED')),
    ListTile(leading:const Icon(Icons.location_on_outlined,color:green),title:Text(countryName)),
    const SizedBox(height:12),
    Padding(padding:const EdgeInsets.symmetric(horizontal:20,vertical:6),child:SizedBox(width:double.infinity,child:FilledButton.icon(onPressed:_sendFeedback,icon:const Icon(Icons.campaign_outlined),label:const Text('Complaints & Suggestions / شكاوى واقتراحات')))),
    Padding(padding:const EdgeInsets.symmetric(horizontal:20,vertical:4),child:SizedBox(width:double.infinity,child:OutlinedButton.icon(onPressed:_showFeedbackHistory,icon:const Icon(Icons.history),label:const Text('My reports & suggestions / سجل الشكاوى والاقتراحات')))),
    if (supabaseReady && Supabase.instance.client.auth.currentUser != null)
      FutureBuilder<bool>(
        future: _isCurrentUserSupport(),
        builder: (context, snapshot) => snapshot.data == true
          ? Padding(
              padding: const EdgeInsets.symmetric(horizontal:20, vertical:6),
              child: SizedBox(width:double.infinity,child:FilledButton.icon(
                onPressed:_showAdminFeedbackPanel,
                icon:const Icon(Icons.support_agent),
                label:Text(tr('Support: customer complaints inbox')),
              )),
            )
          : const SizedBox.shrink(),
      ),
    if (supabaseReady && Supabase.instance.client.auth.currentUser != null)
      FutureBuilder<bool>(
        future: _isCurrentUserOwner(),
        builder: (context, snapshot) => snapshot.data == true
          ? Padding(
              padding: const EdgeInsets.symmetric(horizontal:20, vertical:6),
              child: SizedBox(width:double.infinity,child:FilledButton.icon(
                onPressed:_showOwnerTeamPanel,
                icon:const Icon(Icons.manage_accounts_outlined),
                label:const Text('Owner: manage administrators & support'),
              )),
            )
          : const SizedBox.shrink(),
      ),
    if (supabaseReady && Supabase.instance.client.auth.currentUser != null)
      FutureBuilder<bool>(
        future: _isCurrentUserAdmin(),
        builder: (context, snapshot) => snapshot.data == true
          ? Column(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal:20, vertical:6),
                  child: SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: _showAdminFeedbackPanel,
                      icon: const Icon(Icons.admin_panel_settings_outlined),
                      label: Text(tr('Admin: manage customer reports')),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal:20, vertical:6),
                  child: SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: _showAdminSellerApplicationsPanel,
                      icon: const Icon(Icons.verified_user_outlined),
                      label: Text(tr('Admin: approve seller applications')),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal:20, vertical:6),
                  child: SizedBox(
                    width: double.infinity,
                    child: FilledButton.tonalIcon(
                      onPressed: _showAdminOrdersPanel,
                      icon: const Icon(Icons.receipt_long_outlined),
                      label: Text(tr('Admin: manage orders & sales')),
                    ),
                  ),
                ),
              ],
            )
          : const SizedBox.shrink(),
      ),
    if (supabaseReady && Supabase.instance.client.auth.currentUser != null)
      FutureBuilder<bool>(
        future: _isCurrentUserOwner(),
        builder: (context, snapshot) => snapshot.data == true
          ? Padding(
              padding: const EdgeInsets.symmetric(horizontal:20, vertical:6),
              child: SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: _showAdminCommissionPanel,
                  icon: const Icon(Icons.account_balance_wallet_outlined),
                  label: const Text('Owner: approve seller commission collection'),
                ),
              ),
            )
          : const SizedBox.shrink(),
      ),

    if (supabaseReady && Supabase.instance.client.auth.currentUser != null)
      FutureBuilder<String>(
        future:_currentUserRole(),
        builder:(context,snapshot)=>['seller','admin','owner'].contains(snapshot.data)
          ? Column(children:[
              Padding(padding:const EdgeInsets.symmetric(horizontal:20),child:SizedBox(width:double.infinity,child:FilledButton.icon(onPressed:_addProduct,icon:const Icon(Icons.add_box_outlined),label:Text(tr('Add a product'))))),
              Padding(padding:const EdgeInsets.symmetric(horizontal:20,vertical:8),child:SizedBox(width:double.infinity,child:OutlinedButton.icon(onPressed:()=>setState(()=>tab=0),icon:const Icon(Icons.storefront_outlined),label:Text('View my shop (${myProducts.length} products)')))),
              const Padding(padding:EdgeInsets.all(16),child:Text('Online products are shared with customers. Seller access is granted securely by the company.',textAlign:TextAlign.center,style:TextStyle(fontSize:11,color:Colors.black54))),
            ])
          : const SizedBox.shrink(),
      )
  ]));

  Future<String> _currentUserRole() async {
    if (!supabaseReady) return 'customer';
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) return 'customer';
    try {
      final profile = await Supabase.instance.client
          .from('profiles').select('role').eq('id', user.id).maybeSingle();
      return (profile?['role'] ?? 'customer').toString();
    } catch (e) {
      debugPrint('SokoLink role check: $e');
      return 'customer';
    }
  }

  Future<bool> _isCurrentUserAdmin() async {
    final role = await _currentUserRole();
    return role == 'owner' || role == 'admin';
  }

  Future<bool> _isCurrentUserOwner() async => await _currentUserRole() == 'owner';
  Future<bool> _isCurrentUserSupport() async => await _currentUserRole() == 'support';

  Future<void> _showOwnerTeamPanel() async {
    if (!await _isCurrentUserOwner()) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Owner access is required.')),
      );
      return;
    }
    if (!mounted) return;
    final email = TextEditingController();
    String role = 'support';
    await showModalBottomSheet<void>(
      context: context, isScrollControlled: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, setSheet) => SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(16,16,16,MediaQuery.of(sheetContext).viewInsets.bottom+16),
            child: Column(mainAxisSize: MainAxisSize.min,crossAxisAlignment: CrossAxisAlignment.start,children:[
              const Text('Owner • Team access',style:TextStyle(fontSize:20,fontWeight:FontWeight.w800,color:ink)),
              const SizedBox(height:8),
              const Text('Add an existing SokoLink account as an administrator or customer-support agent. The account must already have signed in once.'),
              const SizedBox(height:10),
              const Text('Current team',style:TextStyle(fontWeight:FontWeight.w800)),
              FutureBuilder<List<dynamic>>(
                future: Supabase.instance.client.rpc('owner_list_team_members'),
                builder:(context,snapshot){
                  if(snapshot.hasError) return Text('Team list unavailable: ${snapshot.error}',style:const TextStyle(fontSize:11,color:Colors.red));
                  if(!snapshot.hasData) return const Padding(padding:EdgeInsets.all(8),child:LinearProgressIndicator());
                  final members=snapshot.data!;
                  if(members.isEmpty) return const Text('No staff accounts yet.',style:TextStyle(fontSize:12));
                  return SizedBox(height:112,child:ListView.builder(
                    itemCount:members.length,
                    itemBuilder:(context,index){
                      final member=members[index] as Map;
                      return ListTile(
                        dense:true,contentPadding:EdgeInsets.zero,
                        leading:Icon(member['role']=='owner'?Icons.workspace_premium:member['role']=='admin'?Icons.admin_panel_settings:Icons.support_agent),
                        title:Text((member['user_email']??'').toString(),style:const TextStyle(fontSize:12)),
                        subtitle:Text((member['role']??'').toString().toUpperCase(),style:const TextStyle(fontSize:10)),
                        onTap:()=>setSheet(()=>email.text=(member['user_email']??'').toString()),
                      );
                    },
                  ));
                },
              ),
              const SizedBox(height:12),
              TextField(controller:email,keyboardType:TextInputType.emailAddress,decoration:InputDecoration(labelText:'Team member login email')),
              const SizedBox(height:8),
              DropdownButtonFormField<String>(value:role,decoration:InputDecoration(labelText:'Role'),items:[
                DropdownMenuItem(value:'support',child:Text(tr('Customer support'))),
                DropdownMenuItem(value:'admin',child:Text(tr('Administrator'))),
                DropdownMenuItem(value:'customer',child:Text(tr('Remove staff access'))),
              ],onChanged:(v)=>setSheet(()=>role=v??'support')),
              const SizedBox(height:12),
              SizedBox(width:double.infinity,child:FilledButton.icon(
                onPressed:() async {
                  final address=email.text.trim();
                  if(!address.contains('@')) { ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(tr('Enter a valid account email.')))); return; }
                  try {
                    await Supabase.instance.client.rpc('owner_set_staff_role',params:{'p_user_email':address,'p_role':role});
                    if(sheetContext.mounted) Navigator.pop(sheetContext);
                    if(mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(tr('Team permissions updated.'))));
                  } catch(e) {
                    if(mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Could not update team access: $e')));
                  }
                },
                icon:const Icon(Icons.shield_outlined),label:Text(tr('Save team permissions')),
              )),
              const SizedBox(height:6),
              const Text('Only the Owner can change staff roles. The Owner role cannot be assigned from this screen.',style:TextStyle(fontSize:11,color:Colors.black54)),
            ]),
          ),
        ),
      ),
    );
  }

  Future<void> _showAdminCommissionPanel() async {
    if (!await _isCurrentUserOwner()) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr('Only the company Owner can approve financial collection.'))),
      );
      return;
    }
    if (!mounted) return;

    Future<List<Map<String, dynamic>>> loadCommissions() => Supabase.instance.client
        .from('seller_commissions')
        .select('id,order_id,seller_id,gross_item_amount_tzs,commission_amount_tzs,status,created_at')
        .order('created_at', ascending: false)
        .limit(100);

    var commissionsFuture = loadCommissions();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, setSheet) => SafeArea(
          child: SizedBox(
            height: MediaQuery.of(sheetContext).size.height * .86,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Text('Seller commission reconciliation',
                          style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: ink)),
                      ),
                      IconButton(
                        tooltip: 'Refresh commissions',
                        onPressed: () => setSheet(() => commissionsFuture = loadCommissions()),
                        icon: const Icon(Icons.refresh),
                      ),
                    ],
                  ),
                  const Text(
                    'Record a commission as collected only after the company has actually received it. This does not transfer or collect money automatically.',
                    style: TextStyle(color: Colors.black54, fontSize: 12),
                  ),
                  const SizedBox(height: 12),
                  Expanded(
                    child: FutureBuilder<List<Map<String, dynamic>>>(
                      future: commissionsFuture,
                      builder: (context, snapshot) {
                        if (snapshot.connectionState == ConnectionState.waiting) {
                          return const Center(child: CircularProgressIndicator());
                        }
                        if (snapshot.hasError) {
                          return Center(child: Text('Could not load commissions: ${snapshot.error}'));
                        }
                        final rows = snapshot.data ?? [];
                        if (rows.isEmpty) return const Center(child: Text('No commission entries yet.'));
                        return ListView.separated(
                          itemCount: rows.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 8),
                          itemBuilder: (context, index) {
                            final row = rows[index];
                            final status = (row['status'] ?? 'payable').toString();
                            return Card(
                              child: Padding(
                                padding: const EdgeInsets.all(12),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text('Order: ${row['order_id']}',
                                      style: const TextStyle(fontWeight: FontWeight.w700)),
                                    Text('Seller ID: ${row['seller_id']}',
                                      style: const TextStyle(fontSize: 11, color: Colors.black54)),
                                    Text('Sale value: ${formatTzs(row['gross_item_amount_tzs'])}'),
                                    Text('5% commission: ${formatTzs(row['commission_amount_tzs'])}',
                                      style: const TextStyle(fontWeight: FontWeight.w800, color: ink)),
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      children: [
                                        Chip(label: Text(status)),
                                        if (status == 'payable')
                                          FilledButton.tonal(
                                            onPressed: () async {
                                              final reference = TextEditingController();
                                              final savedReference = await showDialog<String>(
                                                context: sheetContext,
                                                builder: (dialogContext) => AlertDialog(
                                                  title: const Text('Record commission collection'),
                                                  content: TextField(
                                                    controller: reference,
                                                    autofocus: true,
                                                    decoration: InputDecoration(
                                                      labelText: 'Receipt / transfer reference',
                                                      hintText: 'Required',
                                                    ),
                                                  ),
                                                  actions: [
                                                    TextButton(onPressed: () => Navigator.pop(dialogContext), child: Text(tr('Cancel'))),
                                                    FilledButton(
                                                      onPressed: () {
                                                        final value = reference.text.trim();
                                                        if (value.isNotEmpty) Navigator.pop(dialogContext, value);
                                                      },
                                                      child: const Text('Confirm received'),
                                                    ),
                                                  ],
                                                ),
                                              );
                                              reference.dispose();
                                              if (savedReference == null || savedReference.trim().isEmpty) return;
                                              try {
                                                final user = Supabase.instance.client.auth.currentUser;
                                                if (user == null) throw Exception('Sign in again to continue.');
                                                final updatedRows = await Supabase.instance.client
                                                    .from('seller_commissions')
                                                    .update({
                                                      'status': 'collected',
                                                      'settled_at': DateTime.now().toUtc().toIso8601String(),
                                                      'settlement_reference': savedReference.trim(),
                                                      'collected_by': user.id,
                                                    })
                                                    .eq('id', row['id'])
                                                    .eq('status', 'payable')
                                                    .select('id');
                                                if ((updatedRows as List).isEmpty) {
                                                  throw Exception('This commission was already reconciled or is no longer payable.');
                                                }
                                                if (!mounted || !sheetContext.mounted) return;
                                                setSheet(() => commissionsFuture = loadCommissions());
                                                ScaffoldMessenger.of(context).showSnackBar(
                                                  const SnackBar(content: Text('Commission collection recorded.')),
                                                );
                                              } catch (e) {
                                                if (mounted) ScaffoldMessenger.of(context).showSnackBar(
                                                  SnackBar(content: Text('Could not record collection: $e')),
                                                );
                                              }
                                            },
                                            child: const Text('Mark collected'),
                                          ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _showAdminOrdersPanel() async {
    if (!await _isCurrentUserAdmin()) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Admin access is required.')),
      );
      return;
    }
    if (!mounted) return;
    final ownerCanReviewPayments = await _isCurrentUserOwner();

    Future<List<Map<String, dynamic>>> loadOrders() => Supabase.instance.client
        .from('orders')
        .select('id,order_number,customer_name,customer_phone,delivery_address,total_tzs,status,payment_method,payment_status,payment_reference,created_at,order_items(product_name,quantity,line_total_tzs)')
        .order('created_at', ascending: false)
        .limit(100);

    var ordersFuture = loadOrders();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, setSheet) => SafeArea(
          child: SizedBox(
            height: MediaQuery.of(sheetContext).size.height * .88,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Text('Orders & sales management',
                          style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: ink)),
                      ),
                      IconButton(
                        tooltip: 'Refresh orders',
                        onPressed: () => setSheet(() => ordersFuture = loadOrders()),
                        icon: const Icon(Icons.refresh),
                      ),
                    ],
                  ),
                  const Text(
                    'Update delivery and sale status. Commission is recorded when an eligible order is completed.',
                    style: TextStyle(color: Colors.black54, fontSize: 12),
                  ),
                  const SizedBox(height: 12),
                  Expanded(
                    child: FutureBuilder<List<Map<String, dynamic>>>(
                      future: ordersFuture,
                      builder: (context, snapshot) {
                        if (snapshot.connectionState == ConnectionState.waiting) {
                          return const Center(child: CircularProgressIndicator());
                        }
                        if (snapshot.hasError) {
                          return Center(child: Text('Could not load orders: ${snapshot.error}'));
                        }
                        final rows = snapshot.data ?? [];
                        if (rows.isEmpty) return const Center(child: Text('No orders yet.'));
                        return ListView.separated(
                          itemCount: rows.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 8),
                          itemBuilder: (context, index) {
                            final row = rows[index];
                            final status = (row['status'] ?? 'pending').toString();
                            final items = (row['order_items'] as List? ?? [])
                                .map((item) => '${item['product_name'] ?? 'Item'} × ${item['quantity'] ?? 1}')
                                .join(', ');
                            final paymentMethod = (row['payment_method'] ?? 'cash_on_delivery').toString();
                            final paymentStatus = (row['payment_status'] ?? 'unpaid').toString();
                            final reference = (row['payment_reference'] ?? '').toString();
                            return Card(
                              child: Padding(
                                padding: const EdgeInsets.all(12),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Expanded(child: Text(
                                          (row['order_number'] ?? row['id']).toString(),
                                          style: const TextStyle(fontWeight: FontWeight.w800),
                                        )),
                                        Chip(label: Text(status.replaceAll('_', ' '))),
                                      ],
                                    ),
                                    Text('${row['customer_name'] ?? ''} • ${row['customer_phone'] ?? ''}'),
                                    Text((row['delivery_address'] ?? '').toString(),
                                      style: const TextStyle(color: Colors.black54, fontSize: 12)),
                                    const SizedBox(height: 5),
                                    Text('Items: $items'),
                                    Text('Total: ${formatTzs(row['total_tzs'] ?? 0)}',
                                      style: const TextStyle(fontWeight: FontWeight.w800, color: ink)),
                                    Text('Payment: $paymentMethod • $paymentStatus',
                                      style: const TextStyle(fontSize: 12, color: Colors.black54)),
                                    if (reference.isNotEmpty)
                                      Text('Reference: $reference',
                                        style: const TextStyle(fontSize: 12, color: Colors.black54)),
                                    if (paymentStatus == 'pending_review' && ownerCanReviewPayments)
                                      Align(
                                        alignment: Alignment.centerRight,
                                        child: TextButton.icon(
                                          onPressed: () async {
                                            final verified = await showDialog<bool>(
                                              context: sheetContext,
                                              builder: (dialogContext) => AlertDialog(
                                                title: const Text('Review manual payment'),
                                                content: Text('Have you checked the payment in the company account and confirmed this reference?\n\n$reference'),
                                                actions: [
                                                  TextButton(
                                                    onPressed: () => Navigator.pop(dialogContext, false),
                                                    child: const Text('Mark not received'),
                                                  ),
                                                  FilledButton(
                                                    onPressed: () => Navigator.pop(dialogContext, true),
                                                    child: const Text('Confirm received'),
                                                  ),
                                                ],
                                              ),
                                            );
                                            if (verified == null) return;
                                            try {
                                              await Supabase.instance.client.rpc(
                                                'admin_review_order_payment',
                                                params: {'p_order_id': row['id'], 'p_mark_paid': verified},
                                              );
                                              if (!mounted || !sheetContext.mounted) return;
                                              setSheet(() => ordersFuture = loadOrders());
                                              ScaffoldMessenger.of(context).showSnackBar(
                                                SnackBar(content: Text(verified ? 'Payment verified.' : 'Payment marked as not received.')),
                                              );
                                            } catch (e) {
                                              if (mounted) ScaffoldMessenger.of(context).showSnackBar(
                                                SnackBar(content: Text('Could not review payment: $e')),
                                              );
                                            }
                                          },
                                          icon: const Icon(Icons.verified_outlined),
                                          label: const Text('Review payment reference'),
                                        ),
                                      ),
                                    const SizedBox(height: 8),
                                    Align(
                                      alignment: Alignment.centerRight,
                                      child: OutlinedButton.icon(
                                        onPressed: () async {
                                          var nextStatus = status;
                                          final selected = await showDialog<String>(
                                            context: sheetContext,
                                            builder: (dialogContext) => StatefulBuilder(
                                              builder: (dialogContext, setDialog) => AlertDialog(
                                                title: const Text('Update order status'),
                                                content: DropdownButtonFormField<String>(
                                                  value: nextStatus,
                                                  decoration: InputDecoration(labelText: 'New status'),
                                                  items: [
                                                    if (status == 'awaiting_payment')
                                                      const DropdownMenuItem(value: 'awaiting_payment', child: Text('Awaiting payment')),
                                                    const DropdownMenuItem(value: 'pending', child: Text('Pending')),
                                                    const DropdownMenuItem(value: 'confirmed', child: Text('Confirmed')),
                                                    const DropdownMenuItem(value: 'preparing', child: Text('Preparing')),
                                                    const DropdownMenuItem(value: 'out_for_delivery', child: Text('Out for delivery')),
                                                    const DropdownMenuItem(value: 'completed', child: Text('Completed')),
                                                    const DropdownMenuItem(value: 'cancelled', child: Text('Cancelled')),
                                                    const DropdownMenuItem(value: 'returned', child: Text('Returned')),
                                                    const DropdownMenuItem(value: 'refunded', child: Text('Refunded')),
                                                  ],
                                                  onChanged: (value) => setDialog(() => nextStatus = value ?? status),
                                                ),
                                                actions: [
                                                  TextButton(onPressed: () => Navigator.pop(dialogContext), child: Text(tr('Cancel'))),
                                                  FilledButton(onPressed: () => Navigator.pop(dialogContext, nextStatus), child: Text(tr('Save'))),
                                                ],
                                              ),
                                            ),
                                          );
                                          if (selected == null || selected == status) return;
                                          try {
                                            await Supabase.instance.client.rpc(
                                              'admin_update_order_status',
                                              params: {'p_order_id': row['id'], 'p_new_status': selected},
                                            );
                                            if (!mounted || !sheetContext.mounted) return;
                                            setSheet(() => ordersFuture = loadOrders());
                                            ScaffoldMessenger.of(context).showSnackBar(
                                              const SnackBar(content: Text('Order status updated.')),
                                            );
                                          } catch (e) {
                                            if (mounted) ScaffoldMessenger.of(context).showSnackBar(
                                              SnackBar(content: Text('Could not update order: $e')),
                                            );
                                          }
                                        },
                                        icon: const Icon(Icons.edit_outlined),
                                        label: Text(tr('Update status')),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _showAdminFeedbackPanel() async {
    final role = await _currentUserRole();
    if (!['owner','admin','support'].contains(role)) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Support or administrator access is required.')),
      );
      return;
    }
    if (!mounted) return;
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, setSheet) => SafeArea(
          child: SizedBox(
            height: MediaQuery.of(sheetContext).size.height * .88,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Customer complaints & suggestions',
                    style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: ink)),
                  const SizedBox(height: 6),
                  const Text('Review reports, update their status, and send a reply to the customer.',
                    style: TextStyle(color: Colors.black54, fontSize: 12)),
                  const SizedBox(height: 12),
                  Expanded(
                    child: FutureBuilder<List<Map<String, dynamic>>>(
                      future: Supabase.instance.client
                        .from('customer_feedback')
                        .select('id,user_id,type,subject,details,status,admin_reply,created_at')
                        .order('created_at', ascending: false)
                        .limit(100),
                      builder: (context, snapshot) {
                        if (snapshot.connectionState == ConnectionState.waiting) {
                          return const Center(child: CircularProgressIndicator());
                        }
                        if (snapshot.hasError) {
                          return Center(child: Text('Could not load reports: ${snapshot.error}'));
                        }
                        final rows = snapshot.data ?? [];
                        if (rows.isEmpty) return const Center(child: Text('No customer reports yet.'));
                        return ListView.separated(
                          itemCount: rows.length,
                          separatorBuilder: (_, __) => const Divider(height: 20),
                          itemBuilder: (context, index) {
                            final row = rows[index];
                            final status = (row['status'] ?? 'received').toString();
                            final type = (row['type'] ?? 'other').toString().replaceAll('_', ' ');
                            final created = DateTime.tryParse((row['created_at'] ?? '').toString());
                            return Card(
                              child: Padding(
                                padding: const EdgeInsets.all(12),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(children: [
                                      Expanded(child: Text((row['subject'] ?? '').toString(),
                                        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15))),
                                      Chip(label: Text(status.replaceAll('_', ' '))),
                                    ]),
                                    Text('${type.toUpperCase()} • Customer ID: ${row['user_id']}',
                                      style: const TextStyle(fontSize: 10, color: Colors.black54)),
                                    if (created != null)
                                      Text(created.toLocal().toString().substring(0, 16),
                                        style: const TextStyle(fontSize: 11, color: Colors.black54)),
                                    const SizedBox(height: 8),
                                    Text((row['details'] ?? '').toString()),
                                    if ((row['admin_reply'] ?? '').toString().trim().isNotEmpty) ...[
                                      const SizedBox(height: 8),
                                      Text('Previous reply: ${row['admin_reply']}',
                                        style: const TextStyle(color: green, fontWeight: FontWeight.w600)),
                                    ],
                                    const SizedBox(height: 8),
                                    Align(
                                      alignment: Alignment.centerRight,
                                      child: FilledButton.tonalIcon(
                                        onPressed: () async {
                                          final reply = TextEditingController(text: (row['admin_reply'] ?? '').toString());
                                          String nextStatus = status;
                                          final form = GlobalKey<FormState>();
                                          final saved = await showDialog<bool>(
                                            context: sheetContext,
                                            builder: (dialogContext) => StatefulBuilder(
                                              builder: (dialogContext, setDialog) => AlertDialog(
                                                title: const Text('Update customer report'),
                                                content: Form(
                                                  key: form,
                                                  child: Column(
                                                    mainAxisSize: MainAxisSize.min,
                                                    children: [
                                                      DropdownButtonFormField<String>(
                                                        value: nextStatus,
                                                        decoration: InputDecoration(labelText: 'Status'),
                                                        items: const [
                                                          DropdownMenuItem(value: 'received', child: Text('Received')),
                                                          DropdownMenuItem(value: 'under_review', child: Text('Under review')),
                                                          DropdownMenuItem(value: 'in_progress', child: Text('In progress')),
                                                          DropdownMenuItem(value: 'resolved', child: Text('Resolved')),
                                                          DropdownMenuItem(value: 'closed', child: Text('Closed')),
                                                        ],
                                                        onChanged: (value) => setDialog(() => nextStatus = value ?? 'received'),
                                                      ),
                                                      const SizedBox(height: 12),
                                                      TextFormField(
                                                        controller: reply,
                                                        maxLines: 4,
                                                        decoration: InputDecoration(labelText: 'Reply to customer'),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                                actions: [
                                                  TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: Text(tr('Cancel'))),
                                                  FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Save update')),
                                                ],
                                              ),
                                            ),
                                          );
                                          if (saved != true) return;
                                          try {
                                            await Supabase.instance.client
                                              .from('customer_feedback')
                                              .update({
                                                'status': nextStatus,
                                                'admin_reply': reply.text.trim().isEmpty ? null : reply.text.trim(),
                                                'updated_at': DateTime.now().toUtc().toIso8601String(),
                                              })
                                              .eq('id', row['id']);
                                            if (sheetContext.mounted) {
                                              setSheet(() {});
                                              ScaffoldMessenger.of(context).showSnackBar(
                                                const SnackBar(content: Text('Customer report updated.')),
                                              );
                                            }
                                          } catch (e) {
                                            if (mounted) ScaffoldMessenger.of(context).showSnackBar(
                                              SnackBar(content: Text('Update failed. Check that the latest feedback SQL migrations are applied.')),
                                            );
                                          } finally {
                                            reply.dispose();
                                          }
                                        },
                                        icon: const Icon(Icons.edit_outlined),
                                        label: Text(tr('Review / reply')),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _sendFeedback() async {
    final user = supabaseReady ? Supabase.instance.client.auth.currentUser : null;
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please sign in with email before sending a report or suggestion.')));
      return;
    }
    String kind = 'complaint';
    final subject = TextEditingController();
    final details = TextEditingController();
    final form = GlobalKey<FormState>();
    await showDialog(context: context, builder: (dialogContext) => StatefulBuilder(builder: (dialogContext, setDialog) => AlertDialog(
      title: const Text('Complaints & Suggestions'),
      content: Form(key: form, child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
        DropdownButtonFormField<String>(
          value: kind,
          decoration: InputDecoration(labelText: 'Report type'),
          items: const [
            DropdownMenuItem(value: 'complaint', child: Text('Complaint / شكوى')),
            DropdownMenuItem(value: 'suggestion', child: Text('Suggestion / اقتراح')),
            DropdownMenuItem(value: 'service_issue', child: Text('Service issue / قصور في الخدمة')),
            DropdownMenuItem(value: 'other', child: Text('Other / أخرى')),
          ],
          onChanged: (v) => setDialog(() => kind = v ?? 'complaint'),
        ),
        TextFormField(controller: subject, decoration: InputDecoration(labelText: 'Subject / عنوان البلاغ'), validator: (v) => v == null || v.trim().isEmpty ? 'Please enter a subject' : null),
        TextFormField(controller: details, maxLines: 5, decoration: InputDecoration(labelText: 'Details / التفاصيل'), validator: (v) => v == null || v.trim().length < 10 ? 'Please add more details (at least 10 characters)' : null),
      ]))),
      actions: [
        TextButton(onPressed: () => Navigator.pop(dialogContext), child: Text(tr('Cancel'))),
        FilledButton.icon(onPressed: () async {
          if (!form.currentState!.validate()) return;
          try {
            await Supabase.instance.client.from('customer_feedback').insert({
              'user_id': user.id,
              'type': kind,
              'subject': subject.text.trim(),
              'details': details.text.trim(),
              'status': 'received',
            });
            if (dialogContext.mounted) Navigator.pop(dialogContext);
            if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Your report was submitted. You can follow it in your report history.')));
          } catch (e) {
            if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Could not submit. Please try again after the feedback database update is applied.')));
          }
        }, icon: const Icon(Icons.send), label: Text(tr('Send'))),
      ],
    )));
  }

  Future<void> _showFeedbackHistory() async {
    final user = supabaseReady ? Supabase.instance.client.auth.currentUser : null;
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please sign in with email to view your report history.')));
      return;
    }
    await showModalBottomSheet(context: context, isScrollControlled: true, builder: (sheetContext) => SafeArea(
      child: SizedBox(height: MediaQuery.of(sheetContext).size.height * .75, child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('My reports & suggestions', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: ink)),
          const SizedBox(height: 12),
          Expanded(child: FutureBuilder<List<Map<String, dynamic>>>(
            future: Supabase.instance.client.from('customer_feedback').select('id,type,subject,details,status,created_at,admin_reply').eq('user_id', user.id).order('created_at', ascending: false).limit(50),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
              if (snapshot.hasError) return Center(child: Text(tr('Could not load history. Apply the feedback database update and try again.')));
              final rows = snapshot.data ?? [];
              if (rows.isEmpty) return const Center(child: Text('No reports or suggestions yet.'));
              return ListView.separated(itemCount: rows.length, separatorBuilder: (_, __) => const Divider(), itemBuilder: (context, i) {
                final row = rows[i];
                final type = (row['type'] ?? '').toString();
                final status = (row['status'] ?? 'received').toString();
                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(type == 'suggestion' ? Icons.lightbulb_outline : Icons.report_problem_outlined, color: green),
                  title: Text((row['subject'] ?? '').toString(), style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text('${type.replaceAll('_', ' ')} • ${row['details'] ?? ''}${row['admin_reply'] == null ? '' : '\nReply: ${row['admin_reply']}'}'),
                  trailing: Chip(label: Text(status)),
                );
              });
            },
          )),
        ]),
      )),
    ));
  }

  Future<void> _showAdminSellerApplicationsPanel() async {
    if (!await _isCurrentUserAdmin()) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Admin access is required.')),
      );
      return;
    }
    if (!mounted) return;
    Future<List<Map<String, dynamic>>> loadApplications() => Supabase.instance.client
        .from('seller_applications')
        .select('id,user_id,business_name,contact_phone,location,status,admin_note,created_at,reviewed_at')
        .eq('status', 'pending')
        .order('created_at', ascending: false)
        .limit(100);
    var applicationsFuture = loadApplications();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, setSheet) => SafeArea(
          child: SizedBox(
            height: MediaQuery.of(sheetContext).size.height * .88,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    const Expanded(child: Text('Seller applications',
                      style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: ink))),
                    IconButton(
                      tooltip: 'Refresh applications',
                      onPressed: () => setSheet(() => applicationsFuture = loadApplications()),
                      icon: const Icon(Icons.refresh),
                    ),
                  ]),
                  const Text('Approve genuine sellers here. Approval automatically grants seller access.',
                    style: TextStyle(fontSize: 12, color: Colors.black54)),
                  const SizedBox(height: 12),
                  Expanded(child: FutureBuilder<List<Map<String, dynamic>>>(
                    future: applicationsFuture,
                    builder: (context, snapshot) {
                      if (snapshot.connectionState == ConnectionState.waiting) {
                        return const Center(child: CircularProgressIndicator());
                      }
                      if (snapshot.hasError) {
                        return Center(child: Text('Could not load seller applications: ${snapshot.error}'));
                      }
                      final rows = snapshot.data ?? [];
                      if (rows.isEmpty) return const Center(child: Text('No seller applications yet.'));
                      return ListView.separated(
                        itemCount: rows.length,
                        separatorBuilder: (_, __) => const Divider(height: 18),
                        itemBuilder: (context, index) {
                          final row = rows[index];
                          final status = (row['status'] ?? 'pending').toString();
                          return Card(child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Row(children: [
                                Expanded(child: Text((row['business_name'] ?? 'Seller').toString(),
                                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16))),
                                Chip(label: Text(status.toUpperCase())),
                              ]),
                              Text('Phone: ${row['contact_phone'] ?? ''}'),
                              Text('Area: ${row['location'] ?? ''}'),
                              SelectableText('Account ID: ${row['user_id'] ?? ''}',
                                style: const TextStyle(fontSize: 10, color: Colors.black54)),
                              if ((row['admin_note'] ?? '').toString().isNotEmpty)
                                Text('Admin note: ${row['admin_note']}'),
                              if (status == 'pending') ...[
                                const SizedBox(height: 10),
                                Row(children: [
                                  Expanded(child: OutlinedButton(
                                    onPressed: () async {
                                      try {
                                        await Supabase.instance.client.from('seller_applications')
                                          .update({'status': 'rejected', 'reviewed_at': DateTime.now().toUtc().toIso8601String()})
                                          .eq('id', row['id']);
                                        setSheet(() => applicationsFuture = loadApplications());
                                      } catch (e) {
                                        if (mounted) ScaffoldMessenger.of(context).showSnackBar(
                                          SnackBar(content: Text('Could not reject application: $e')));
                                      }
                                    },
                                    child: const Text('Reject'),
                                  )),
                                  const SizedBox(width: 8),
                                  Expanded(child: FilledButton.icon(
                                    onPressed: () async {
                                      try {
                                        await Supabase.instance.client.from('seller_applications')
                                          .update({'status': 'approved', 'reviewed_at': DateTime.now().toUtc().toIso8601String()})
                                          .eq('id', row['id']);
                                        setSheet(() => applicationsFuture = loadApplications());
                                        if (mounted) ScaffoldMessenger.of(context).showSnackBar(
                                          const SnackBar(content: Text('Seller approved. Seller access is now enabled.')));
                                      } catch (e) {
                                        if (mounted) ScaffoldMessenger.of(context).showSnackBar(
                                          SnackBar(content: Text('Could not approve seller: $e')));
                                      }
                                    },
                                    icon: const Icon(Icons.check_circle_outline),
                                    label: Text(tr('Approve seller')),
                                  )),
                                ]),
                              ],
                            ]),
                          ));
                        },
                      );
                    },
                  )),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _requestSellerAccess() async {
    final user = supabaseReady ? Supabase.instance.client.auth.currentUser : null;
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Sign in with your email before requesting seller access.')));
      return;
    }
    final business = TextEditingController();
    final phone = TextEditingController();
    final area = TextEditingController();
    final form = GlobalKey<FormState>();
    await showDialog(context: context, builder: (dialogContext) => AlertDialog(
      title: const Text('Become a SokoLink seller'),
      content: Form(key: form, child: SingleChildScrollView(child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('Send your details. The SokoLink team will review your request before seller access is granted.'),
          const SizedBox(height: 12),
          TextFormField(controller: business, decoration: InputDecoration(labelText: 'Name / business name'), validator: (v) => v == null || v.trim().isEmpty ? 'Enter your name or business name' : null),
          TextFormField(controller: phone, keyboardType: TextInputType.phone, decoration: InputDecoration(labelText: 'Contact phone'), validator: (v) => v == null || v.trim().length < 8 ? 'Enter a valid phone number' : null),
          TextFormField(controller: area, decoration: InputDecoration(labelText: 'City / area'), validator: (v) => v == null || v.trim().isEmpty ? 'Enter your area' : null),
        ],
      ))),
      actions: [
        TextButton(onPressed: () => Navigator.pop(dialogContext), child: Text(tr('Cancel'))),
        FilledButton(onPressed: () async {
          if (!form.currentState!.validate()) return;
          try {
            final client = Supabase.instance.client;
            final previous = await client.from('seller_applications').select('status').eq('user_id', user.id).maybeSingle();
            if (previous != null) {
              if (dialogContext.mounted) Navigator.pop(dialogContext);
              final status = (previous['status'] ?? 'pending').toString();
              if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(status == 'approved' ? 'Seller access is already approved.' : status == 'rejected' ? 'Your request was declined. Please contact support.' : 'Your seller request is awaiting review.')));
              return;
            }
            await client.from('seller_applications').insert({
              'user_id': user.id,
              'business_name': business.text.trim(),
              'contact_phone': phone.text.trim(),
              'location': area.text.trim(),
            });
            if (dialogContext.mounted) Navigator.pop(dialogContext);
            if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Seller request submitted for review.')));
          } catch (e) {
            if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not submit seller request. Please try again after the seller database update is applied.')));
          }
        }, child: const Text('Submit request')),
      ],
    ));
  }

  Future<void> _testServerConnection() async {
    if (supabaseUrl.isEmpty || supabaseAnonKey.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Supabase URL or public key is missing from this build.')));
      return;
    }
    showDialog(context:context,barrierDismissible:false,builder:(ctx)=>const AlertDialog(
      content:Row(children:[CircularProgressIndicator(),SizedBox(width:16),Expanded(child:Text('Testing internet, Supabase, and authentication service...'))]),
    ));
    final client=HttpClient()..connectionTimeout=const Duration(seconds:12);
    final results=<String>[];
    Future<void> check(String label, Uri uri, {bool withApiKey=false}) async {
      try {
        final addresses=await InternetAddress.lookup(uri.host).timeout(const Duration(seconds:12));
        final ips=addresses.map((a)=>a.address).join(', ');
        final request=await client.getUrl(uri).timeout(const Duration(seconds:12));
        if(withApiKey) request.headers.set('apikey',supabaseAnonKey);
        final response=await request.close().timeout(const Duration(seconds:15));
        final body=await response.transform(utf8.decoder).join().timeout(const Duration(seconds:8));
        results.add('$label: HTTP ${response.statusCode}\nIP: $ips\nResponse: ${body.length>250?body.substring(0,250):body}');
      } catch(e) {
        results.add('$label: FAILED\n${e.runtimeType}: $e');
      }
    }
    await check('General internet (example.com)',Uri.parse('https://example.com'));
    await check('Supabase server root',Uri.parse(supabaseUrl));
    final authSettingsUri=Uri.parse(supabaseUrl.replaceFirst(RegExp(r'/+$'), '') + '/auth/v1/settings');
    await check('Supabase Auth service + public API key',authSettingsUri,withApiKey:true);
    client.close(force:true);
    if(!mounted) return;
    Navigator.of(context,rootNavigator:true).pop();
    await showDialog(context:context,builder:(ctx)=>AlertDialog(
      title:const Text('SokoLink connection test'),
      content:SingleChildScrollView(child:SelectableText(results.join('\n\n'))),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:Text(tr('Close')))],
    ));
  }

  Future<void> _emailSignIn() async {
    final email = TextEditingController();
    final password = TextEditingController();
    final form = GlobalKey<FormState>();
    bool createAccount = false;
    bool busy = false;
    await showDialog(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setDialog)=>AlertDialog(
      title:Text(createAccount ? 'Create your SokoLink account' : 'Sign in to SokoLink'),
      content:Form(key:form,child:Column(mainAxisSize:MainAxisSize.min,children:[
        TextFormField(controller:email,keyboardType:TextInputType.emailAddress,autofillHints:const [AutofillHints.email],decoration:InputDecoration(labelText:'Email address',hintText:'name@example.com'),validator:(v)=>v==null||!v.trim().contains('@')?'Enter a valid email address':null),
        const SizedBox(height:12),
        TextFormField(controller:password,obscureText:true,autofillHints:const [AutofillHints.password],decoration:InputDecoration(labelText:'Password'),validator:(v)=>v==null||v.length<6?'Use at least 6 characters':null),
        const SizedBox(height:10),
        TextButton(onPressed:busy?null:()=>setDialog(()=>createAccount=!createAccount),child:Text(createAccount?'Already have an account? Sign in':'New to SokoLink? Create an account'))
      ])),
      actions:[TextButton(onPressed:busy?null:()=>Navigator.pop(ctx),child:Text(tr('Cancel'))),FilledButton(onPressed:busy?null:() async {
        if(!form.currentState!.validate()) return;
        setDialog(()=>busy=true);
        try {
          if(createAccount) {
            final response = await Supabase.instance.client.auth.signUp(email:email.text.trim(),password:password.text, emailRedirectTo:'sokolink://login-callback/');
            _roleFuture=null;
            if(ctx.mounted) Navigator.pop(ctx);
            if(mounted) {
              await _loadOnlineProducts();
              await _loadOnlineOrders();
              setState((){});
              final needsEmailConfirmation = response.session == null;
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(needsEmailConfirmation?'Account created. Check your email to confirm it, then sign in.':'Your SokoLink account has been created and you are signed in.')));
            }
          } else {
            await Supabase.instance.client.auth.signInWithPassword(email:email.text.trim(),password:password.text);
            _roleFuture=null;
            if(ctx.mounted) Navigator.pop(ctx);
            if(mounted) { await _loadOnlineProducts(); await _loadOnlineOrders(); setState((){}); ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('You are signed in to SokoLink.'))); }
          }
        } catch(e) {
          setDialog(()=>busy=false);
          if(mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Account sign-in failed: $e')));
        }
      },child:Text(busy?'Please wait...':createAccount?'Create account':'Sign in'))]
    )));
  }

  Future<void> _addProduct() async {
    final name=TextEditingController(),price=TextEditingController(),description=TextEditingController();
    String location=defaultCity;
    String category='Phones & Tablets',condition='Used - Good condition';
    final photos=<XFile>[]; XFile? video;
    final picker=ImagePicker(); final form=GlobalKey<FormState>();
    bool publishing=false;
    String publishStatus='Preparing your listing...';
    await showDialog(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setDialog)=>AlertDialog(
      title:const Text('Create a used-item listing'),
      content:Form(key:form,child:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
        if(publishing) Padding(padding:const EdgeInsets.only(bottom:12),child:Row(children:[const SizedBox(width:20,height:20,child:CircularProgressIndicator(strokeWidth:2)),const SizedBox(width:10),Expanded(child:Text(publishStatus,style:const TextStyle(fontSize:13,fontWeight:FontWeight.w600)))])),
        OutlinedButton.icon(onPressed:publishing?null:() async {final files=await picker.pickMultiImage(imageQuality:82,maxWidth:1600);if(files.isNotEmpty)setDialog(()=>photos.addAll(files.take(10-photos.length)));},icon:const Icon(Icons.add_photo_alternate_outlined),label:Text('Add photos (${photos.length}/10)')),
        if(photos.isNotEmpty) SizedBox(height:90,child:ListView(scrollDirection:Axis.horizontal,children:List.generate(photos.length,(i)=>Padding(padding:const EdgeInsets.only(right:8),child:Stack(children:[ClipRRect(borderRadius:BorderRadius.circular(10),child:Image.file(File(photos[i].path),width:82,height:82,fit:BoxFit.cover)),Positioned(right:0,top:0,child:InkWell(onTap:publishing?null:()=>setDialog(()=>photos.removeAt(i)),child:const CircleAvatar(radius:11,backgroundColor:Colors.black54,child:Icon(Icons.close,size:14,color:Colors.white))))]))))),
        OutlinedButton.icon(onPressed:publishing?null:() async {final f=await picker.pickVideo(source:ImageSource.gallery,maxDuration:const Duration(seconds:60));if(f!=null)setDialog(()=>video=f);},icon:const Icon(Icons.video_library_outlined),label:Text(video==null?'Add video (up to 60 seconds)':'Video selected • change video')),
        if(video!=null) Text(video!.name,style:const TextStyle(fontSize:11,color:green)),
        TextFormField(controller:name,enabled:!publishing,decoration:InputDecoration(labelText:'Item title'),validator:(v)=>v==null||v.trim().isEmpty?'Enter item title':null),
        TextFormField(controller:price,enabled:!publishing,keyboardType:TextInputType.number,inputFormatters:[ThousandsSeparatorInputFormatter()],decoration:InputDecoration(labelText:'Price (TZS)'),validator:(v)=>v==null||int.tryParse(v.replaceAll(',','').trim())==null?'Enter valid price':null),
        DropdownButtonFormField<String>(value:location,decoration:InputDecoration(labelText:'Region'),isExpanded:true,items:regions.map((v)=>DropdownMenuItem(value:v,child:Text(v))).toList(),onChanged:publishing?null:(v)=>setDialog(()=>location=v??'Dar es Salaam')),
        TextFormField(controller:description,enabled:!publishing,maxLines:3,decoration:InputDecoration(labelText:'Description')),
        const SizedBox(height:8),DropdownButtonFormField<String>(value:condition,decoration:InputDecoration(labelText:'Item condition'),items:['New','Used - Like new','Used - Excellent condition','Used - Good condition','Used - Fair condition','Needs repair'].map((v)=>DropdownMenuItem(value:v,child:Text(v))).toList(),onChanged:publishing?null:(v)=>setDialog(()=>condition=v??'Used - Good condition')),
        DropdownButtonFormField<String>(value:category,decoration:InputDecoration(labelText:'Category'),isExpanded:true,items:cats.where((v)=>v!='All').map((v)=>DropdownMenuItem(value:v,child:Text(v))).toList(),onChanged:publishing?null:(v)=>setDialog(()=>category=v??'Other')),
      ]))),
      actions:[TextButton(onPressed:publishing?null:()=>Navigator.pop(ctx),child:Text(tr('Cancel'))),FilledButton(onPressed:publishing?null:() async {
        if(!form.currentState!.validate())return;
        if(photos.isEmpty){ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('At least one real item photo is required.')));return;}
        final amount=int.parse(price.text.replaceAll(',','').trim());
        final user=supabaseReady?Supabase.instance.client.auth.currentUser:null;
        if(supabaseReady&&user==null){ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Sign in first to publish a listing.')));return;}
        setDialog(() { publishing=true; publishStatus='Checking seller access...'; });
        try{
          if(supabaseReady){
            final profile=await Supabase.instance.client.from('profiles').select('role').eq('id',user!.id).maybeSingle();
            if(profile==null||!['seller','admin','owner'].contains(profile['role'])){
              setDialog(() { publishing=false; publishStatus='Preparing your listing...'; });
              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Seller access has not yet been approved.')));
              return;
            }
            final urls=<String>[];
            for(var i=0;i<photos.length;i++){
              setDialog(()=>publishStatus='Uploading photo ${i+1} of ${photos.length}...');
              final photo=photos[i];
              final ext=photo.path.split('.').last.toLowerCase();
              final path='${user.id}/${DateTime.now().microsecondsSinceEpoch}.$ext';
              await Supabase.instance.client.storage.from('sokotena-products').uploadBinary(path,await File(photo.path).readAsBytes());
              urls.add(Supabase.instance.client.storage.from('sokotena-products').getPublicUrl(path));
            }
            String? videoUrl;
            if(video!=null){
              setDialog(()=>publishStatus='Uploading your video...');
              final ext=video!.path.split('.').last.toLowerCase();
              final path='${user.id}/videos/${DateTime.now().microsecondsSinceEpoch}.$ext';
              await Supabase.instance.client.storage.from('sokotena-products').uploadBinary(path,await File(video!.path).readAsBytes(),fileOptions:FileOptions(contentType:ext=='mov'?'video/quicktime':'video/mp4'));
              videoUrl=Supabase.instance.client.storage.from('sokotena-products').getPublicUrl(path);
            }
            setDialog(()=>publishStatus='Publishing your listing...');
            final row=await Supabase.instance.client.from('products').insert({'seller_id':user.id,'name':name.text.trim(),'category':category,'description':description.text.trim(),'price_tzs':amount,'price_amount':amount,'price_currency':currencyCode,'country_code':countryCode,'location':location,'image_url':urls.first,'image_urls':urls,'video_url':videoUrl,'condition':condition,'emoji':'🛍️','is_active':true}).select().single();
            final product=Product(row['id'].toString(),row['name'],row['category'],row['emoji'],row['price_amount'].toString(),row['location'],row['description'],imageUrl:urls.first,imageUrls:urls,videoUrl:videoUrl,condition:condition);
            setState(()=>myProducts.insert(0,product));
          }else{
            setDialog(()=>publishStatus='Saving photos on this phone...');
            final paths=await Future.wait(photos.map(_persistPickedImage));
            final product=Product('user-${DateTime.now().microsecondsSinceEpoch}',name.text.trim(),category,'🛍️',amount.toString(),location,description.text.trim(),imagePath:paths.first,imagePaths:paths,videoUrl:video?.path,condition:condition);
            setState(()=>myProducts.insert(0,product));await _saveProducts();
          }
        }catch(e){
          setDialog(() { publishing=false; publishStatus='Preparing your listing...'; });
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Publishing failed: $e')));
          return;
        }
        if(ctx.mounted)Navigator.pop(ctx);
        if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(supabaseReady?'Listing published.':'Listing saved on this phone only.')));
      },child:publishing?const SizedBox(width:20,height:20,child:CircularProgressIndicator(strokeWidth:2)):const Text('Publish listing'))]
    )));
  }}, caseSensitive: false).firstMatch(rawQuery);
    final query = locationMatch == null ? rawQuery : rawQuery.substring(0, locationMatch.start).trim();
    final searchLocation = locationMatch?.group(1)?.trim();
    final selectedCategory = category > 0 && category < cats.length ? cats[category] : null;
    if (query.isEmpty && selectedCategory == null && (searchLocation == null || searchLocation.isEmpty)) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Enter a search term, location or choose a category before saving.')));
      return;
    }
    try {
      await Supabase.instance.client.from('saved_searches').insert({
        'user_id': currentUser.id,
        'query_text': query,
        'category': selectedCategory,
        'location': searchLocation,
        'country_code': 'TZ',
      });
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Search saved. We will notify you when a matching listing is published.')));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Could not save this search. It may already exist or the service is unavailable.')));
    }
  }

  Future<void> _shareProduct(Product p) async {
    if (p.id.isEmpty || p.id.startsWith('user-')) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Only online listings can be shared with a product link.')));
      return;
    }
    final remote = p.imageUrls.isNotEmpty ? p.imageUrls : (p.imageUrl == null ? <String>[] : [p.imageUrl!]);
    final local = p.imagePaths.isNotEmpty ? p.imagePaths : (p.imagePath == null ? <String>[] : [p.imagePath!]);
    final link = 'sokolink://product/${p.id}';
    final imageLine = remote.isNotEmpty ? '\nPhoto: ${remote.first}' : '';
    final text = '${p.name}\nTZS ${money(priceOf(p))} • ${p.location}\n${p.description}\nOpen in SokoLink: $link$imageLine';
    final files = <XFile>[];
    try {
      if (local.isNotEmpty && await File(local.first).exists()) {
        files.add(XFile(local.first));
      } else if (remote.isNotEmpty) {
        final client = HttpClient()..connectionTimeout = const Duration(seconds: 10);
        try {
          final request = await client.getUrl(Uri.parse(remote.first)).timeout(const Duration(seconds: 12));
          final response = await request.close().timeout(const Duration(seconds: 15));
          if (response.statusCode == 200) {
            final bytes = await response.fold<List<int>>(<int>[], (a, b) => a..addAll(b));
            final dir = await getTemporaryDirectory();
            final file = File('${dir.path}/sokolink-share-${DateTime.now().microsecondsSinceEpoch}.jpg');
            await file.writeAsBytes(bytes, flush: true);
            files.add(XFile(file.path));
          }
        } finally { client.close(force: true); }
      }
    } catch (e) {
      debugPrint('SokoLink share image unavailable: $e');
    }
    await SharePlus.instance.share(ShareParams(
      title: 'SokoLink • ${p.name}',
      text: text,
      files: files.isEmpty ? null : files,
    ));
  }

  Widget _shop() => CustomScrollView(slivers:[
    SliverToBoxAdapter(child:_header()),
    SliverToBoxAdapter(child:MarketplacePromoBanner(language:appLanguage,onTap:(index)=>_handlePromoAction(index))),
    SliverToBoxAdapter(child:Padding(padding:const EdgeInsets.fromLTRB(20,4,20,16),child:Row(children:[
      Expanded(child:TextField(onChanged:(v)=>setState(()=>search=v),
        decoration:InputDecoration(hintText:tr('Search products...'),prefixIcon:const Icon(Icons.search,color:green),filled:true,fillColor:Colors.white,border:OutlineInputBorder(borderRadius:BorderRadius.circular(16),borderSide:BorderSide.none)))),
      const SizedBox(width:6),
      IconButton(tooltip:'Save this search and get alerts',onPressed:_saveCurrentSearch,icon:const Icon(Icons.notifications_active_outlined,color:green)),
    ]))),
    SliverToBoxAdapter(child:AnimatedWelcomeMarketplaceHero(onTap:()=>_handlePromoAction(0))),
    SliverToBoxAdapter(child:SizedBox(height:76,child:ListView.separated(padding:const EdgeInsets.fromLTRB(20,18,20,4),scrollDirection:Axis.horizontal,itemCount:cats.length,
      separatorBuilder:(_,__)=>const SizedBox(width:9),itemBuilder:(c,i)=>ChoiceChip(label:Text(cats[i]),selected:category==i,onSelected:(_)=>setState(()=>category=i),
      selectedColor:green,backgroundColor:Colors.white,labelStyle:TextStyle(color:category==i?Colors.white:ink,fontWeight:FontWeight.w600),side:BorderSide.none)))),
    SliverToBoxAdapter(child:Padding(padding:const EdgeInsets.fromLTRB(20,18,20,12),child:Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[
      const Text('Popular near you',style:TextStyle(fontSize:20,fontWeight:FontWeight.w800,color:ink)),Text('${shown.length} items',style:const TextStyle(color:Colors.black54))]))),
    SliverPadding(padding:const EdgeInsets.fromLTRB(16,0,16,8),sliver:SliverGrid(delegate:SliverChildBuilderDelegate((c,i)=>_card(shown[i]),childCount:shown.length),
      gridDelegate:const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount:2,mainAxisSpacing:12,crossAxisSpacing:12,childAspectRatio:.73))),
    if (supabaseReady && hasMoreProducts)
      SliverToBoxAdapter(child:Padding(padding:const EdgeInsets.fromLTRB(20,8,20,28),child:Center(child:OutlinedButton.icon(
        onPressed:loadingMoreProducts?null:()=>_loadOnlineProducts(loadMore:true),
        icon:loadingMoreProducts?const SizedBox(width:16,height:16,child:CircularProgressIndicator(strokeWidth:2)):const Icon(Icons.expand_more),
        label:Text(loadingMoreProducts?'Loading...':'Load more products')))))
  ]);

  Widget _productVisual(Product p) {
    final local=p.imagePaths.isNotEmpty?p.imagePaths:(p.imagePath==null?<String>[]:[p.imagePath!]);
    final remote=p.imageUrls.isNotEmpty?p.imageUrls:(p.imageUrl==null?<String>[]:[p.imageUrl!]);
    if(local.isNotEmpty && File(local.first).existsSync()) return ClipRRect(borderRadius:BorderRadius.circular(14),child:Image.file(File(local.first),width:double.infinity,height:double.infinity,fit:BoxFit.cover));
    if(remote.isNotEmpty) return ClipRRect(borderRadius:BorderRadius.circular(14),child:Image.network(remote.first,width:double.infinity,height:double.infinity,fit:BoxFit.cover,errorBuilder:(_,__,___)=>const Center(child:Icon(Icons.broken_image_outlined,size:44))));
    return const Center(child:Icon(Icons.image_not_supported_outlined,size:48,color:Colors.black38));
  }

  Widget _card(Product p) => InkWell(onTap:()=>_details(p),borderRadius:BorderRadius.circular(18),child:Container(
    decoration:BoxDecoration(color:Colors.white,borderRadius:BorderRadius.circular(18),boxShadow:[BoxShadow(color:Colors.black.withOpacity(.035),blurRadius:12,offset:const Offset(0,4))]),
    child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Expanded(child:Stack(children:[
        Container(width:double.infinity,decoration:const BoxDecoration(color:Color(0xFFF0F5FC),borderRadius:BorderRadius.vertical(top:Radius.circular(18))),
          child:_productVisual(p)),
        Positioned(left:8,bottom:8,child:Container(
          padding:const EdgeInsets.symmetric(horizontal:9,vertical:5),
          decoration:BoxDecoration(color:Colors.black.withOpacity(.72),borderRadius:BorderRadius.circular(20)),
          child:Text('${p.imagePaths.length+p.imageUrls.length==0?1:p.imagePaths.length+p.imageUrls.length} ${p.imagePaths.length+p.imageUrls.length==1?'photo':'photos'}',
            style:const TextStyle(color:Colors.white,fontSize:10,fontWeight:FontWeight.w700)))),
        if(p.videoUrl!=null && p.videoUrl!.isNotEmpty)
          Positioned(left:8,top:8,child:Container(padding:const EdgeInsets.symmetric(horizontal:8,vertical:5),
            decoration:BoxDecoration(color:green,borderRadius:BorderRadius.circular(20)),
            child:const Row(mainAxisSize:MainAxisSize.min,children:[Icon(Icons.videocam,size:13,color:Colors.white),SizedBox(width:3),Text('Video',style:TextStyle(color:Colors.white,fontSize:10,fontWeight:FontWeight.w700))]))),
        Positioned(right:5,top:5,child:IconButton(onPressed:()=>setState(()=>saved.contains(p.id)?saved.remove(p.id):saved.add(p.id)),
          icon:Icon(saved.contains(p.id)?Icons.favorite:Icons.favorite_border,color:saved.contains(p.id)?Colors.red:ink)))
      ])),
      Padding(padding:const EdgeInsets.fromLTRB(11,10,11,11),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Text(p.name,maxLines:1,overflow:TextOverflow.ellipsis,style:const TextStyle(fontWeight:FontWeight.w700,fontSize:13,color:ink)),
        Row(children:[const Icon(Icons.location_on_outlined,size:12,color:Colors.black45),Text(p.location,style:const TextStyle(fontSize:10,color:Colors.black54))]),
        const SizedBox(height:8),Row(children:[Expanded(child:Text('$currencyCode ${money(priceOf(p))}',style:const TextStyle(fontWeight:FontWeight.w900,color:green,fontSize:13))),
          InkWell(onTap:()=>add(p),borderRadius:BorderRadius.circular(10),child:Container(padding:const EdgeInsets.all(7),decoration:BoxDecoration(color:green,borderRadius:BorderRadius.circular(10)),child:const Icon(Icons.add,color:Colors.white,size:17)))])
      ]))
    ])));

  Widget _sellerInboxEntry(Product p) => FutureBuilder<Map<String, dynamic>?>(
    future: () async {
      if (!supabaseReady || p.id.isEmpty || p.id.startsWith('user-')) return null;
      return Supabase.instance.client.from('products').select('seller_id').eq('id', p.id).maybeSingle();
    }(),
    builder: (context, snapshot) {
      final currentUser = Supabase.instance.client.auth.currentUser;
      if (!supabaseReady || currentUser == null || snapshot.data?['seller_id'] != currentUser.id) {
        return const SizedBox.shrink();
      }
      return SizedBox(
        width: double.infinity,
        child: OutlinedButton.icon(
          icon: const Icon(Icons.inbox_outlined),
          label: const Text('Open seller message inbox'),
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => const SellerInboxPage()),
          ),
        ),
      );
    },
  );

  Widget _sellerRatingSection(Product p) => FutureBuilder<Map<String,dynamic>?>(
    future: () async {
      if (!supabaseReady || p.id.isEmpty || p.id.startsWith('user-')) return null;
      final product = await Supabase.instance.client.from('products').select('seller_id').eq('id',p.id).maybeSingle();
      if (product == null) return null;
      final sellerId = product['seller_id'];
      final profile = await Supabase.instance.client.from('seller_public_profiles').select('full_name').eq('id',sellerId).maybeSingle();
      final rating = await Supabase.instance.client.from('seller_rating_summary').select('average_stars,rating_count').eq('seller_id',sellerId).maybeSingle();
      final badge = await Supabase.instance.client.from('seller_verified_badges').select('seller_id').eq('seller_id',sellerId).maybeSingle();
      return <String,dynamic>{
        'seller_name': profile?['full_name'] ?? 'SokoLink seller',
        'average_stars': rating?['average_stars'],
        'rating_count': rating?['rating_count'] ?? 0,
        'is_verified': badge != null,
        'seller_id': sellerId,
      };
    }(),
    builder:(context,snapshot) {
      if (!supabaseReady || p.id.isEmpty || p.id.startsWith('user-')) return const SizedBox.shrink();
      if (snapshot.connectionState != ConnectionState.done) return const Padding(
        padding: EdgeInsets.symmetric(vertical: 8),
        child: LinearProgressIndicator(),
      );
      if (snapshot.hasError) return const Text('Seller rating is temporarily unavailable.');
      final rating=snapshot.data;
      final average=(rating?['average_stars'] as num?)?.toDouble() ?? 0;
      final count=(rating?['rating_count'] as num?)?.toInt() ?? 0;
      return Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Row(children:[
          const Icon(Icons.storefront_outlined,color:green),
          const SizedBox(width:8),
          Expanded(child:Text('Seller: ${rating?['seller_name'] ?? 'SokoLink seller'}',
            style:const TextStyle(fontWeight:FontWeight.w700))),
        ]),
        Row(children:[
          const Icon(Icons.verified_user_outlined,color:green),
          const SizedBox(width:8),
          Text(count==0?'Not rated yet':'${average.toStringAsFixed(1)} / 5  •  $count buyer ratings',
            style:const TextStyle(fontWeight:FontWeight.w700)),
        ]),
        if (rating?['is_verified'] == true)
          const Padding(padding:EdgeInsets.only(top:6),child:Chip(
            avatar:Icon(Icons.verified,color:Colors.white,size:16),
            label:Text('VERIFIED SELLER',style:TextStyle(color:Colors.white,fontWeight:FontWeight.w900,fontSize:10)),
            backgroundColor:Color(0xFF1769E0),
          )),
        if (supabaseReady && Supabase.instance.client.auth.currentUser != null)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => MarketplaceReportDialog.show(context, targetType: 'account', reportedUserId: rating?['seller_id']?.toString()),
              icon: const Icon(Icons.flag_outlined, color: Colors.deepOrange),
              label: const Text('Report seller account'),
            ),
          ),
        if(count>0) Row(children:List.generate(5,(i)=>Icon(i<average.round()?Icons.star:Icons.star_border,color:Colors.amber,size:19))),
        if(supabaseReady && Supabase.instance.client.auth.currentUser!=null)
          Align(alignment:Alignment.centerLeft,child:TextButton.icon(
            onPressed:()=>Navigator.of(context).push(MaterialPageRoute<void>(builder:(_)=>SellerRatingPage(productId:p.id,productName:p.name,languageCode:appLanguage))),
            icon:const Icon(Icons.star_rate_outlined),label:Text(tr('Rate this seller after purchase')))),
      ]);
    });

  Product _productFromRelatedRow(Map<String,dynamic> row) => Product(
    row['id'].toString(), (row['name']??'').toString(), (row['category']??'Other').toString(),
    (row['emoji']??'🛍️').toString(), (row['price_tzs']??0).toString(),
    (row['location']??'').toString(), (row['description']??'').toString(),
    imageUrl:row['image_url'] as String?,
    imageUrls:List<String>.from(row['image_urls']??(row['image_url']==null?[]:[row['image_url']])),
    videoUrl:row['video_url'] as String?, condition:row['condition'] as String?,
  );

  Widget _relatedProductStrip(String title,List<Product> items) {
    if(items.isEmpty)return const SizedBox.shrink();
    return Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Padding(padding:const EdgeInsets.only(top:18,bottom:9),child:Text(title,style:const TextStyle(fontSize:17,fontWeight:FontWeight.w900,color:ink))),
      SizedBox(height:174,child:ListView.separated(scrollDirection:Axis.horizontal,itemCount:items.length,
        separatorBuilder:(_,__)=>const SizedBox(width:10),itemBuilder:(context,index){
          final item=items[index];
          final url=item.imageUrls.isNotEmpty?item.imageUrls.first:item.imageUrl;
          return SizedBox(width:132,child:InkWell(borderRadius:BorderRadius.circular(14),onTap:(){
            Navigator.pop(context);
            Future<void>.delayed(const Duration(milliseconds:180),()=>_details(item));
          },child:Container(decoration:BoxDecoration(color:Colors.white,borderRadius:BorderRadius.circular(14),border:Border.all(color:const Color(0xFFE4EDF4)),boxShadow:[BoxShadow(color:ink.withOpacity(.06),blurRadius:9)]),
            child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
              Expanded(child:Stack(fit:StackFit.expand,children:[
                ClipRRect(borderRadius:const BorderRadius.vertical(top:Radius.circular(14)),child:url==null||url.isEmpty
                  ?const ColoredBox(color:Color(0xFFEAF3F7),child:Center(child:Text('Photo pending',style:TextStyle(fontSize:10,color:Colors.black45))))
                  :Image.network(url,fit:BoxFit.cover,errorBuilder:(_,__,___)=>const ColoredBox(color:Color(0xFFEAF3F7),child:Center(child:Text('Photo unavailable',style:TextStyle(fontSize:9,color:Colors.black45)))))),
                if(item.videoUrl!=null&&item.videoUrl!.isNotEmpty)const Positioned(right:6,top:6,child:CircleAvatar(radius:13,backgroundColor:Colors.black54,child:Icon(Icons.play_arrow,color:Colors.white,size:18))),
              ])),
              Padding(padding:const EdgeInsets.fromLTRB(8,7,8,7),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
                Text(item.name,maxLines:1,overflow:TextOverflow.ellipsis,style:const TextStyle(fontSize:11,fontWeight:FontWeight.w800,color:ink)),
                Text('TZS ${money(priceOf(item))}',maxLines:1,style:const TextStyle(fontSize:10,fontWeight:FontWeight.w900,color:green)),
              ]))
            ]))));
        })),
    ]);
  }

  Widget _relatedProductsSection(Product product) => FutureBuilder<Map<String,dynamic>>(
    future:() async {
      if(!supabaseReady||product.id.isEmpty||product.id.startsWith('user-'))return <String,dynamic>{};
      final client=Supabase.instance.client;
      final current=await client.from('products').select('seller_id').eq('id',product.id).maybeSingle();
      final similarRows=await client.from('products')
        .select('id,name,category,emoji,price_tzs,location,description,image_url,image_urls,video_url,condition')
        .eq('category',product.category).neq('id',product.id).limit(12);
      List<dynamic> sellerRows=[];
      final sellerId=current?['seller_id'];
      if(sellerId!=null) {
        sellerRows=await client.from('products')
          .select('id,name,category,emoji,price_tzs,location,description,image_url,image_urls,video_url,condition')
          .eq('seller_id',sellerId).neq('id',product.id).limit(8);
      }
      return <String,dynamic>{'similar':similarRows,'seller':sellerRows};
    }(),
    builder:(context,snapshot){
      if(!supabaseReady||product.id.startsWith('user-'))return const SizedBox.shrink();
      if(snapshot.connectionState==ConnectionState.waiting)return const Padding(padding:EdgeInsets.symmetric(vertical:18),child:Center(child:SizedBox(width:20,height:20,child:CircularProgressIndicator(strokeWidth:2))));
      if(snapshot.hasError||!snapshot.hasData)return const SizedBox.shrink();
      final data=snapshot.data!;
      final similar=(data['similar'] as List? ?? const []).map((row)=>_productFromRelatedRow(Map<String,dynamic>.from(row as Map))).toList();
      final seller=(data['seller'] as List? ?? const []).map((row)=>_productFromRelatedRow(Map<String,dynamic>.from(row as Map))).toList();
      final videos=similar.where((item)=>item.videoUrl!=null&&item.videoUrl!.isNotEmpty).toList();
      return Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        _relatedProductStrip('More from this seller',seller),
        _relatedProductStrip('Similar products',similar),
        _relatedProductStrip('Related product videos',videos),
        if(seller.isEmpty&&similar.isEmpty)const Padding(padding:EdgeInsets.only(top:12),child:Text('More matching listings will appear as sellers add products.',style:TextStyle(fontSize:12,color:Colors.black54))),
      ]);
    },
  );

  void _details(Product p) {
    if (supabaseReady && Supabase.instance.client.auth.currentUser != null && p.id.isNotEmpty && !p.id.startsWith('user-')) {
      Supabase.instance.client.rpc('record_product_view', params: {'p_product_id': p.id}).catchError((e) {
        debugPrint('SokoLink product view tracking unavailable: $e');
        return false;
      });
    }
    final local=p.imagePaths.isNotEmpty?p.imagePaths:(p.imagePath==null?<String>[]:[p.imagePath!]);
    final remote=p.imageUrls.isNotEmpty?p.imageUrls:(p.imageUrl==null?<String>[]:[p.imageUrl!]);
    final photoCount=local.length+remote.length;
    var currentPhotoIndex=0;
    showModalBottomSheet(context:context,isScrollControlled:true,shape:const RoundedRectangleBorder(borderRadius:BorderRadius.vertical(top:Radius.circular(24))),
      builder:(ctx)=>StatefulBuilder(builder:(ctx,setSheet)=>Padding(padding:const EdgeInsets.all(20),child:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.start,children:[
      if(photoCount>0)
        SizedBox(height:230,child:Stack(children:[
          PageView(
            onPageChanged:(index)=>setSheet(()=>currentPhotoIndex=index),
            children:[
              ...local.map((path)=>ClipRRect(borderRadius:BorderRadius.circular(14),child:Image.file(File(path),fit:BoxFit.cover,width:double.infinity))),
              ...remote.map((url)=>ClipRRect(borderRadius:BorderRadius.circular(14),child:Image.network(url,fit:BoxFit.cover,width:double.infinity,errorBuilder:(_,__,___)=>const Center(child:Icon(Icons.broken_image_outlined,size:45))))),
            ],
          ),
          Positioned(left:10,bottom:10,child:Container(padding:const EdgeInsets.symmetric(horizontal:10,vertical:6),
            decoration:BoxDecoration(color:Colors.black.withOpacity(.72),borderRadius:BorderRadius.circular(20)),
            child:Text('${tr('Photo')} ${(currentPhotoIndex+1).clamp(1,photoCount)} of $photoCount',style:const TextStyle(color:Colors.white,fontWeight:FontWeight.w700,fontSize:12)))),
        ])),
      if(p.videoUrl!=null && p.videoUrl!.isNotEmpty)
        Padding(padding:const EdgeInsets.only(top:8),child:Align(alignment:Alignment.centerLeft,child:Chip(avatar:const Icon(Icons.videocam,color:Colors.white,size:16),label:const Text('Video available',style:TextStyle(color:Colors.white)),backgroundColor:green))),
      
      const SizedBox(height:14),
      Text(p.name,style:const TextStyle(fontSize:22,fontWeight:FontWeight.w800,color:ink)),
      Text('TZS ${money(priceOf(p))} • ${p.location}',style:const TextStyle(color:green,fontWeight:FontWeight.bold)),
      const SizedBox(height:8),
      Text('${tr('Category:')} ${p.category}'),
      Text('${tr('Condition:')} ${p.condition == null ? tr('Not specified') : p.condition}'),
      const SizedBox(height:12),
      Text(p.description.isEmpty ? 'No additional description provided by the seller.' : p.description),
      if(p.videoUrl!=null && p.videoUrl!.isNotEmpty) Padding(padding:const EdgeInsets.only(top:16),child:ProductVideoPlayer(url:p.videoUrl!)),
      const SizedBox(height:14),
      _sellerRatingSection(p),
      _relatedProductsSection(p),
      const SizedBox(height:16),
      Container(width:double.infinity,padding:const EdgeInsets.all(12),decoration:BoxDecoration(color:const Color(0xFFFFF7E6),borderRadius:BorderRadius.circular(12)),child:Text('${tr('SAFETY NOTICE')}: Keep all communication and arrangements inside SokoLink. Do not share phone numbers, email addresses or external links, and do not pay or complete a deal outside the app. This helps protect both buyer and seller.',style:TextStyle(fontSize:12,fontWeight:FontWeight.w600))),
      const SizedBox(height:12),
      if(p.id.isNotEmpty && !p.id.startsWith('user-'))
        SizedBox(width:double.infinity,child:OutlinedButton.icon(
          onPressed:()=>_shareProduct(p),
          icon:const Icon(Icons.share_outlined),
          label:const Text('Share product • WhatsApp and more'),
        )),
      if(supabaseReady && Supabase.instance.client.auth.currentUser != null && p.id.isNotEmpty && !p.id.startsWith('user-'))
        SizedBox(width:double.infinity,child:TextButton.icon(
          onPressed:()=>MarketplaceReportDialog.show(context,targetType:'listing',productId:p.id),
          icon:const Icon(Icons.flag_outlined,color:Colors.deepOrange),
          label:const Text('Report this listing'),
        )),
      if(supabaseReady && Supabase.instance.client.auth.currentUser != null && p.id.isNotEmpty && !p.id.startsWith('user-'))
        SizedBox(width:double.infinity,child:OutlinedButton.icon(
          icon:const Icon(Icons.chat_bubble_outline),
          label:Text(tr('Chat with seller')),
          onPressed:(){
            Navigator.pop(ctx);
            Navigator.of(context).push(MaterialPageRoute<void>(builder:(_)=>ProductChatPage(productId:p.id,productName:p.name)));
          },
        )),
      _sellerInboxEntry(p),
      const SizedBox(height:8),
      SizedBox(width:double.infinity,child:FilledButton(onPressed:(){add(p);Navigator.pop(ctx);ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(tr('Added to cart'))));},child:Text(tr('Add to cart'))))
    ])))));

  }

  Widget _saved() => _simpleList('Saved products',myProducts.where((p)=>saved.contains(p.id)).toList(),'No saved products yet');
  Widget _simpleList(String title,List<Product> list,String empty) => Column(children:[
    _header(),Padding(padding:const EdgeInsets.all(20),child:Align(alignment:Alignment.centerLeft,child:Text(title,style:const TextStyle(fontSize:22,fontWeight:FontWeight.w800,color:ink)))),
    if(list.isEmpty) Expanded(child:Center(child:Text(empty,style:const TextStyle(color:Colors.black54))))
    else Expanded(child:ListView(children:list.map((p)=>ListTile(leading:Text(p.emoji,style:const TextStyle(fontSize:30)),title:Text(p.name),subtitle:Text('${formatTzs(priceOf(p))} • ${p.location}'),trailing:IconButton(icon:const Icon(Icons.add_shopping_cart,color:green),onPressed:()=>add(p)))).toList()))
  ]);

  Widget _cart() => Column(children:[
    _header(),const Padding(padding:EdgeInsets.all(20),child:Align(alignment:Alignment.centerLeft,child:Text('Your cart',style:TextStyle(fontSize:22,fontWeight:FontWeight.w800,color:ink)))),
    if(cart.isEmpty) Expanded(child:Center(child:Text(tr('Your cart is empty')))),
    if(cart.isNotEmpty) Expanded(child:ListView(children:myProducts.where((p)=>cart.containsKey(p.id)).map((p)=>ListTile(
      leading:Text(p.emoji,style:const TextStyle(fontSize:30)),
      title:Text(p.name),
      subtitle:Text('${formatTzs(priceOf(p))} each • Tap to view item and seller details'),
      onTap:()=>_details(p),
      trailing:Row(mainAxisSize:MainAxisSize.min,children:[
        IconButton(tooltip:'View item details',onPressed:()=>_details(p),icon:const Icon(Icons.info_outline,color:green)),
        IconButton(tooltip:'Decrease quantity',onPressed:()=>changeQty(p,-1),icon:const Icon(Icons.remove_circle_outline)),
        Text('${cart[p.id]}'),
        IconButton(tooltip:'Increase quantity',onPressed:()=>changeQty(p,1),icon:const Icon(Icons.add_circle_outline,color:green))
      ]))).toList())),
    if(cart.isNotEmpty) Padding(padding:const EdgeInsets.all(20),child:Column(children:[
      Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[const Text('Subtotal',style:TextStyle(fontSize:16)),Text('TZS ${money(total)}',style:const TextStyle(fontSize:18,fontWeight:FontWeight.w900,color:green))]),
      const SizedBox(height:12),SizedBox(width:double.infinity,child:FilledButton(onPressed:_checkout,child:Text(tr('Continue to checkout'))))
    ]))
  ]);

  void _checkout() {
    if (countryCode=='KE') {
      showDialog(context:context,builder:(ctx)=>AlertDialog(
        title:const Text('Kenya checkout is coming soon'),
        content:const Text('Kenya listings and KES prices are being prepared. Orders, delivery and payment in Kenya will be enabled after the Kenya payment and delivery setup is completed.'),
        actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('OK'))],
      ));
      return;
    }
    final name=TextEditingController(), phone=TextEditingController(), address=TextEditingController(), paymentReference=TextEditingController();
    final form=GlobalKey<FormState>();
    final orderImages=<XFile>[];
    var fulfillmentMethod='delivery';
    var paymentMethod='cash_on_delivery';
    var selectedRegion='Dar es Salaam';
    var selectedDistrict=regionDistricts[selectedRegion]!.first;
    var selectedWard=regionDistrictWards['$selectedRegion|$selectedDistrict']!.first;
    final picker=ImagePicker();
    var submittingOrder=false;
    var submitStatus='Submitting your order...';
    showModalBottomSheet(context:context,isScrollControlled:true,useSafeArea:true,backgroundColor:Colors.white,shape:const RoundedRectangleBorder(borderRadius:BorderRadius.vertical(top:Radius.circular(24))),
      builder:(ctx)=>StatefulBuilder(builder:(ctx,setModalState)=>AnimatedPadding(duration:const Duration(milliseconds:180),curve:Curves.easeOut,padding:EdgeInsets.fromLTRB(20,24,20,MediaQuery.of(ctx).viewInsets.bottom+24),child:Form(key:form,child:SingleChildScrollView(key:const PageStorageKey('sokolink-checkout-scroll'),keyboardDismissBehavior:ScrollViewKeyboardDismissBehavior.onDrag,child:Column(crossAxisAlignment:CrossAxisAlignment.start,mainAxisSize:MainAxisSize.min,children:[
        const Text('Checkout',style:TextStyle(fontSize:24,fontWeight:FontWeight.w900,color:ink)),
        const SizedBox(height:8),Text('Total: $currencyCode ${money(total)}',style:const TextStyle(color:green,fontWeight:FontWeight.bold)),
        const SizedBox(height:16),TextFormField(controller:name,decoration:InputDecoration(labelText:tr('Full name'),border:OutlineInputBorder()),validator:(v)=>v==null||v.trim().isEmpty?tr('Enter your name'):null),
        const SizedBox(height:12),TextFormField(controller:phone,keyboardType:TextInputType.phone,decoration:InputDecoration(labelText:tr('Phone number'),hintText:countryCode=='KE'?'+254...':'+255...',border:const OutlineInputBorder()),validator:(v)=>v==null||v.trim().length<8?tr('Enter a valid phone number'):null),
        const SizedBox(height:16),
        const Text('Delivery option',style:TextStyle(fontSize:16,fontWeight:FontWeight.w800,color:ink)),
        RadioListTile<String>(contentPadding:EdgeInsets.zero,value:'delivery',groupValue:fulfillmentMethod,title:Text(tr('Delivery to my address')),subtitle:Text(tr('Choose your region and district')),onChanged:(v)=>setModalState(()=>fulfillmentMethod=v!)),
        RadioListTile<String>(contentPadding:EdgeInsets.zero,value:'pickup',groupValue:fulfillmentMethod,title:Text(tr('Pickup from seller')),subtitle:Text(tr('I will collect the item myself')),onChanged:(v)=>setModalState(()=>fulfillmentMethod=v!)),
        if(fulfillmentMethod=='delivery') ...[
          const SizedBox(height:8),
          DropdownButtonFormField<String>(value:selectedRegion,isExpanded:true,decoration:InputDecoration(labelText:'Region (Mkoa)'),items:regions.map((v)=>DropdownMenuItem(value:v,child:Text(v))).toList(),onChanged:(v){setModalState(() { selectedRegion=v??regions.first; selectedDistrict=regionDistricts[selectedRegion]!.first; selectedWard=regionDistrictWards['$selectedRegion|$selectedDistrict']!.first; });}),
          const SizedBox(height:12),
          DropdownButtonFormField<String>(value:selectedDistrict,isExpanded:true,decoration:InputDecoration(labelText:'District / Area (Wilaya)'),items:(regionDistricts[selectedRegion]??[]).map((v)=>DropdownMenuItem(value:v,child:Text(v))).toList(),onChanged:(v){setModalState(() { selectedDistrict=v??selectedDistrict; final wards=regionDistrictWards['$selectedRegion|$selectedDistrict']??[]; selectedWard=wards.isNotEmpty?wards.first:''; });}),
          const SizedBox(height:12),
          DropdownButtonFormField<String>(value:selectedWard.isEmpty?null:selectedWard,isExpanded:true,decoration:InputDecoration(labelText:'Ward / Local area (Kata)'),items:(regionDistrictWards['$selectedRegion|$selectedDistrict']??[]).map((v)=>DropdownMenuItem(value:v,child:Text(v))).toList(),onChanged:(v)=>setModalState(()=>selectedWard=v??'')),
          const SizedBox(height:12),
          TextFormField(controller:address,maxLines:2,decoration:InputDecoration(labelText:tr('Street, neighbourhood or landmark (optional)'),hintText:tr('House number, street or nearby landmark'))),
        ] else
          const Padding(padding:EdgeInsets.symmetric(vertical:12),child:Text('No delivery address is needed for pickup.',style:TextStyle(color:Colors.black54))),
        const SizedBox(height:12),
        OutlinedButton.icon(onPressed:() async { final picked=await picker.pickMultiImage(imageQuality:82,maxWidth:1600); if(picked.isNotEmpty) { final saved=await Future.wait(picked.map(_persistPickedImage)); setModalState(() { orderImages.addAll(saved.map((path)=>XFile(path))); }); } },icon:const Icon(Icons.add_photo_alternate_outlined),label:Text('Attach photos (${orderImages.length})')),
        if(orderImages.isNotEmpty) SizedBox(height:86,child:ListView(scrollDirection:Axis.horizontal,children:orderImages.map((x)=>Padding(padding:const EdgeInsets.only(right:8),child:ClipRRect(borderRadius:BorderRadius.circular(10),child:Image.file(File(x.path),width:86,height:86,fit:BoxFit.cover)))).toList())),
        const SizedBox(height:16),
        const Text('Payment method',style:TextStyle(fontSize:16,fontWeight:FontWeight.w800,color:ink)),
        RadioListTile<String>(contentPadding:EdgeInsets.zero,value:'cash_on_delivery',groupValue:paymentMethod,title:Text(tr('Cash on delivery')),subtitle:Text(tr('Pay when you receive or collect your order.')),onChanged:(v)=>setModalState(()=>paymentMethod=v!)),
        RadioListTile<String>(contentPadding:EdgeInsets.zero,value:'nmb_bank',groupValue:paymentMethod,title:Text(tr('NMB Bank transfer')),subtitle:const Text('Account: 24710060884 • Automan Bey Company Limited'),onChanged:(v)=>setModalState(()=>paymentMethod=v!)),
        RadioListTile<String>(contentPadding:EdgeInsets.zero,value:'vodacom_lipa',groupValue:paymentMethod,title:Text(tr('Vodacom Lipa')),subtitle:const Text('Business number: 352261376 • Automan Bey Company Limited'),onChanged:(v)=>setModalState(()=>paymentMethod=v!)),
        RadioListTile<String>(contentPadding:EdgeInsets.zero,value:'mixx_by_yas',groupValue:paymentMethod,title:Text(tr('Mixx by Yas')),subtitle:const Text('Business number: 178504977 • Automan Bey Company Limited'),onChanged:(v)=>setModalState(()=>paymentMethod=v!)),
        if(paymentMethod!='cash_on_delivery') ...[
          const SizedBox(height:8),
          TextFormField(controller:paymentReference,decoration:InputDecoration(labelText:tr('Payment transaction reference (after payment)'),hintText:'Enter transaction ID / reference',border:OutlineInputBorder()),validator:(v)=>paymentMethod!='cash_on_delivery'&&(v==null||v.trim().isEmpty)?'Enter the payment reference after sending payment':null),
          const Padding(padding:EdgeInsets.only(top:6),child:Text('Your payment will be checked by the company. This app does not confirm mobile-money or bank payments automatically yet.',style:TextStyle(fontSize:12,color:Colors.black54))),
        ],
        const SizedBox(height:12),
        SizedBox(width:double.infinity,child:FilledButton(
          style:FilledButton.styleFrom(backgroundColor:green,foregroundColor:Colors.white,minimumSize:const Size.fromHeight(54),disabledBackgroundColor:green,disabledForegroundColor:Colors.white),
          onPressed:submittingOrder?null:(){
            if(!form.currentState!.validate())return;
            if(fulfillmentMethod=='delivery' && selectedWard.isEmpty){ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(tr('Please choose your ward / local area.'))));return;}
            final destination=fulfillmentMethod=='pickup'?'Pickup from seller':'Tanzania, $selectedRegion, $selectedDistrict, $selectedWard${address.text.trim().isEmpty?'':', ${address.text.trim()}'}';
            _submitOrder(ctx,form,name,phone,address,orderImages,destination,paymentMethod,paymentReference.text.trim(),(busy,status)=>setModalState((){submittingOrder=busy;submitStatus=status;}));
          },
          child:submittingOrder?Row(mainAxisAlignment:MainAxisAlignment.center,children:[const SizedBox(width:19,height:19,child:CircularProgressIndicator(strokeWidth:2.2,color:Colors.white)),const SizedBox(width:12),Flexible(child:Text(submitStatus,maxLines:1,overflow:TextOverflow.ellipsis))]):Text(paymentMethod=='cash_on_delivery'?'Place order • Cash on delivery':'Place order • Pay by ${paymentMethod=='nmb_bank'?'NMB Bank':paymentMethod=='vodacom_lipa'?'Vodacom Lipa':'Mixx by Yas'}'),
        ))
      ]))))));
  }

  Future<void> _submitOrder(BuildContext sheetContext, GlobalKey<FormState> form, TextEditingController name, TextEditingController phone, TextEditingController address, List<XFile> orderImages, String deliveryAddress, String paymentMethod, String paymentReference, void Function(bool,String) setOrderBusy) async {
    if (!form.currentState!.validate()) return;
    setOrderBusy(true,'Submitting your order...');
    if (!supabaseReady) {
      final itemSummary = myProducts.where((p)=>cart.containsKey(p.id)).map((p)=>p.name + ' x' + cart[p.id].toString()).join(', ');
      setState(() { orders.insert(0,LocalOrder('ST-' + DateTime.now().millisecondsSinceEpoch.toString(),name.text.trim(),phone.text.trim(),deliveryAddress,itemSummary,money(total),orderImages.map((x)=>x.path).toList())); cart.clear(); tab=3; });
      setOrderBusy(false,'Order saved');
      if (sheetContext.mounted) Navigator.pop(sheetContext);
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(tr('Order saved on this phone only. Online service is not active yet.'))));
      return;
    }
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(tr('Sign in from Account before placing an online order.'))));
      return;
    }
    final selected = myProducts.where((p)=>cart.containsKey(p.id)).toList();
    final uuidPattern = RegExp(r'^[0-9a-fA-F-]{36}');
    if (selected.isEmpty || selected.any((p)=>p.id.length != 36 || !uuidPattern.hasMatch(p.id))) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(tr('Please choose products published in the online marketplace.'))));
      return;
    }
    try {
      // The database creates the order and its items atomically.
      // A later photo-upload problem must not make the customer retry
      // and accidentally create a duplicate order.
      final orderId = await Supabase.instance.client.rpc('place_marketplace_order',params:{
        'p_customer_name':name.text.trim(),
        'p_customer_phone':phone.text.trim(),
        'p_delivery_address':deliveryAddress,
        'p_payment_method':paymentMethod,
        'p_payment_reference':paymentReference,
        'p_items':selected.map((p)=>{'product_id':p.id,'quantity':cart[p.id]}).toList()
      });
      setOrderBusy(true,'Generating your order reference...');
      // Read the persisted order number directly first. This uses the
      // customer's existing "read own orders" RLS policy and avoids making
      // successful order creation depend on an optional helper RPC.
      String orderNumber = '';
      try {
        final orderRow = await Supabase.instance.client
            .from('orders')
            .select('order_number')
            .eq('id', orderId.toString())
            .maybeSingle();
        orderNumber = orderRow?['order_number']?.toString() ?? '';
      } catch (readError) {
        debugPrint('SokoLink direct order number lookup failed: $readError');
      }
      // Keep compatibility with databases where the helper RPC is available.
      if (orderNumber.isEmpty) {
        try {
          final orderNumberResult = await Supabase.instance.client.rpc(
            'get_my_order_number',
            params: {'p_order_id': orderId.toString()},
          );
          orderNumber = orderNumberResult?.toString() ?? '';
        } catch (rpcError) {
          debugPrint('SokoLink order number RPC fallback failed: $rpcError');
        }
      }
      if (orderNumber.isEmpty || orderNumber == 'null') {
        throw Exception('Order was created, but its saved reference number could not be read. Check My Orders before trying again.');
      }

      var photosUploaded = true;
      if(orderImages.isNotEmpty) setOrderBusy(true,'Uploading attached photos...');
      for (final photo in orderImages) {
        try {
          final ext = photo.path.split('.').last.toLowerCase();
          final objectPath = user.id + '/' + orderId.toString() + '/' + DateTime.now().microsecondsSinceEpoch.toString() + '.' + ext;
          await Supabase.instance.client.storage.from('sokotena-order-photos').uploadBinary(objectPath,await File(photo.path).readAsBytes());
        } catch (photoError) {
          photosUploaded = false;
          debugPrint('SokoLink order photo upload failed: $photoError');
        }
      }

      final itemSummary = selected.map((p)=>p.name + ' x' + cart[p.id].toString()).join(', ');
      setOrderBusy(true,'Finishing your order...');
      setState(() { orders.insert(0,LocalOrder(orderNumber,name.text.trim(),phone.text.trim(),deliveryAddress,itemSummary,money(total),orderImages.map((x)=>x.path).toList(),online:true)); cart.clear(); tab=3; });
      await _loadOnlineOrders();
      if (sheetContext.mounted) Navigator.pop(sheetContext);
      if (mounted) {
        await showDialog<void>(
          context: context,
          barrierDismissible: false,
          builder: (dialogContext) => AlertDialog(
            title: Text(tr('Order confirmed')),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(tr('Your order reference code is:')),
                const SizedBox(height: 12),
                SelectableText(orderNumber, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: green)),
                if (!photosUploaded) ...[
                  const SizedBox(height: 12),
                  Text(tr('One or more attached photos could not be uploaded.')),
                ],
              ],
            ),
            actions: [TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('OK'))],
          ),
        );
      }
    } catch (e) {
      setOrderBusy(false,'Could not submit order');
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Order could not be submitted: ' + e.toString())));
    }
  }
  Widget _orders() {
    final orderCards = orders.map((order) {
      final photoWidgets = order.imagePaths
          .where((path) => File(path).existsSync())
          .map((path) => ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Image.file(
                  File(path),
                  width: 72,
                  height: 72,
                  fit: BoxFit.cover,
                ),
              ))
          .toList();

      return Card(
        margin: const EdgeInsets.fromLTRB(16, 4, 16, 10),
        child: InkWell(borderRadius: BorderRadius.circular(20), onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => OrderDetailsPage(order: order.details ?? {'order_number': order.number, 'customer_name': order.customer, 'customer_phone': order.phone, 'delivery_address': order.address, 'total_tzs': order.total, 'status': order.status}, translate: tr))), child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                order.number,
                style: const TextStyle(
                  fontWeight: FontWeight.w900,
                  color: green,
                ),
              ),
              Text(order.items),
              const SizedBox(height: 6),
              Text('${formatTzs(order.total)} • Cash on delivery'),
              Text('Delivery: ${order.address}'),
              Text('Contact: ${order.phone}'),
              if (photoWidgets.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: photoWidgets,
                  ),
                ),
              const SizedBox(height: 8),
              Text(
                order.online ? 'COD order — payment due on delivery.' : 'Local draft — not submitted.',
                style: TextStyle(fontSize: 11, color: Colors.deepOrange),
              ),
              if (order.online && order.id != null &&
                  const ['confirmed','preparing','out_for_delivery','completed'].contains(order.status))
                Align(
                  alignment: Alignment.centerRight,
                  child: OutlinedButton.icon(
                    onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
                      builder: (_) => OrderChatPage(orderId: order.id!, orderNumber: order.number),
                    )),
                    icon: const Icon(Icons.chat_bubble_outline),
                    label: Text(tr('Chat about this order')),
                  ),
                ),
            ],
          ),
        )),
      );
    }).toList();

    return Column(
      children: [
        _header(),
        const Padding(
          padding: EdgeInsets.all(20),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Text(
              'My orders',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: ink,
              ),
            ),
          ),
        ),
        if (orders.isEmpty)
          Expanded(
            child: Center(child: Text(tr('No orders yet'))),
          )
        else
          Expanded(
            child: ListView(children: orderCards),
          ),
      ],
    );
  }

  Future<void> _handlePromoAction(int actionIndex) async {
    if (!mounted) return;
    setState(() => tab = 4);
    var user = supabaseReady ? Supabase.instance.client.auth.currentUser : null;
    if (user == null) {
      await _emailSignIn();
      user = supabaseReady ? Supabase.instance.client.auth.currentUser : null;
      if (user == null || !mounted) return;
    }
    if (actionIndex == 0) return;
    final role = await _currentUserRole();
    if (!mounted) return;
    if (role == 'seller') {
      if (actionIndex == 3) {
        await _addProduct();
      } else {
        await _requestSuperSellerMembership();
      }
    } else if (role == 'customer') {
      await _requestSellerAccess();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Open your account to manage seller access and promotional plans.')),
      );
    }
  }

  Future<void> _requestSuperSellerMembership() async {
    final user = Supabase.instance.client.auth.currentUser;
    if (!supabaseReady || user == null) return;
    try {
      final active = await Supabase.instance.client.from('super_seller_memberships')
        .select('plan_code,ends_at').eq('seller_id', user.id).eq('status', 'active')
        .gt('ends_at', DateTime.now().toUtc().toIso8601String())
        .order('ends_at', ascending: false).limit(1).maybeSingle();
      if (active != null) {
        if (!mounted) return;
        await showDialog<void>(context: context, builder: (ctx) => AlertDialog(
          title: Text(tr('Super Seller is active')),
          content: Text('Your 5% commission waiver and featured placement are active until ${active['ends_at']}.'),
          actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: Text(tr('Close')))],
        ));
        return;
      }
      final pending = await Supabase.instance.client.from('super_seller_memberships')
        .select('id').eq('seller_id', user.id).eq('status', 'pending_review').limit(1).maybeSingle();
      if (pending != null) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Your Super Seller payment is awaiting owner review.')));
        return;
      }
    } catch (e) {
      debugPrint('Super Seller status check failed: $e');
    }
    String plan = 'super_6_months';
    String paymentMethod = 'nmb_bank';
    final reference = TextEditingController();
    final form = GlobalKey<FormState>();
    bool busy = false;
    await showDialog<void>(context: context, builder: (ctx) => StatefulBuilder(
      builder: (ctx, setDialog) => AlertDialog(
        title: Text(tr('Join Super Seller')),
        content: Form(key: form, child: SingleChildScrollView(child: Column(
          mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Your 5% platform commission is waived only after the company verifies and approves your payment.'),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              value: plan, decoration: InputDecoration(labelText: 'Membership plan'),
              items: const [
                DropdownMenuItem(value: 'super_6_months', child: Text('6 months • TZS 250,000')),
                DropdownMenuItem(value: 'super_12_months', child: Text('12 months • TZS 400,000')),
              ],
              onChanged: busy ? null : (v) => setDialog(() => plan = v ?? 'super_6_months'),
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              value: paymentMethod, decoration: InputDecoration(labelText: 'Payment method'),
              items: [
                DropdownMenuItem(value: 'nmb_bank', child: Text('NMB Bank')),
                DropdownMenuItem(value: 'vodacom_lipa', child: Text(tr('Vodacom Lipa'))),
                DropdownMenuItem(value: 'mixx_by_yas', child: Text(tr('Mixx by Yas'))),
              ],
              onChanged: busy ? null : (v) => setDialog(() => paymentMethod = v ?? 'nmb_bank'),
            ),
            const SizedBox(height: 8),
            if (paymentMethod == 'nmb_bank') const Text('NMB Account: 24710060884 • Automan Bey Company Limited', style: TextStyle(fontSize: 12)),
            if (paymentMethod == 'vodacom_lipa') const Text('Vodacom Lipa Business Number: 352261376 • Automan Bey Company Limited', style: TextStyle(fontSize: 12)),
            if (paymentMethod == 'mixx_by_yas') const Text('Mixx by Yas Business Number: 178504977 • Automan Bey Company Limited', style: TextStyle(fontSize: 12)),
            const SizedBox(height: 10),
            TextFormField(controller: reference, decoration: InputDecoration(labelText: 'Payment transaction reference'),
              validator: (v) => v == null || v.trim().length < 3 ? 'Enter the transaction reference after payment' : null),
          ],
        ))),
        actions: [
          TextButton(onPressed: busy ? null : () => Navigator.pop(ctx), child: Text(tr('Cancel'))),
          FilledButton(onPressed: busy ? null : () async {
            if (!form.currentState!.validate()) return;
            setDialog(() => busy = true);
            try {
              await Supabase.instance.client.rpc('request_super_seller_membership', params: {
                'p_plan_code': plan, 'p_payment_method': paymentMethod, 'p_payment_reference': reference.text.trim(),
              });
              if (ctx.mounted) Navigator.pop(ctx);
              if (mounted) ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Payment reference submitted. Membership starts only after owner approval.')),
              );
            } catch (e) {
              setDialog(() => busy = false);
              if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not submit membership request: $e')));
            }
          }, child: Text(busy ? 'Submitting…' : 'Submit payment reference')),
        ],
      ),
    ));
  }

  Future<void> _showSuperSellerReviewPanel() async {
    if (!await _isCurrentUserOwner()) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr('Only the company Owner can approve Super Seller payments.'))));
      return;
    }
    if (!mounted) return;
    Future<List<Map<String, dynamic>>> loadPending() async {
      final rows = await Supabase.instance.client.from('super_seller_memberships')
        .select('id,seller_id,plan_code,amount_tzs,payment_method,payment_reference')
        .eq('status', 'pending_review').order('created_at');
      return List<Map<String, dynamic>>.from(rows);
    }
    var pendingFuture = loadPending();
    await showModalBottomSheet<void>(context: context, isScrollControlled: true, builder: (sheetContext) =>
      StatefulBuilder(builder: (sheetContext, setSheet) => SafeArea(child: SizedBox(
        height: MediaQuery.of(sheetContext).size.height * .82,
        child: Padding(padding: const EdgeInsets.all(16), child: Column(
          crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Super Seller payment reviews', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: ink)),
            const SizedBox(height: 12),
            Expanded(child: FutureBuilder<List<Map<String, dynamic>>>(future: pendingFuture, builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
              if (snapshot.hasError) return Center(child: Text('Could not load requests: ${snapshot.error}'));
              final rows = snapshot.data ?? [];
              if (rows.isEmpty) return const Center(child: Text('No Super Seller payments awaiting review.'));
              return ListView.builder(itemCount: rows.length, itemBuilder: (context, index) {
                final row = rows[index];
                final duration = row['plan_code'] == 'super_12_months' ? '12 months' : '6 months';
                return Card(child: Padding(padding: const EdgeInsets.all(12), child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Seller: ${row['seller_id']}'),
                    Text('$duration • TZS ${money(row['amount_tzs'])}'),
                    Text('Method: ${row['payment_method']}'),
                    SelectableText('Reference: ${row['payment_reference']}'),
                    const SizedBox(height: 8),
                    Row(children: [
                      Expanded(child: OutlinedButton(onPressed: () async {
                        await Supabase.instance.client.rpc('admin_review_super_seller_membership', params: {
                          'p_membership_id': row['id'], 'p_approve': false, 'p_admin_note': 'Payment not verified',
                        });
                        setSheet(() => pendingFuture = loadPending());
                      }, child: const Text('Reject'))),
                      const SizedBox(width: 8),
                      Expanded(child: FilledButton(onPressed: () async {
                        await Supabase.instance.client.rpc('admin_review_super_seller_membership', params: {
                          'p_membership_id': row['id'], 'p_approve': true, 'p_admin_note': null,
                        });
                        setSheet(() => pendingFuture = loadPending());
                      }, child: const Text('Approve & activate'))),
                    ]),
                  ],
                )));
              });
            })),
          ],
        )),
      ))),
    );
  }

  Future<void> _showMyCommissions() async {
    final user = Supabase.instance.client.auth.currentUser;
    if (!supabaseReady || user == null) return;
    try {
      final rows = await Supabase.instance.client
          .from('seller_commissions')
          .select('order_id,gross_item_amount_tzs,commission_rate,commission_amount_tzs,status,created_at')
          .eq('seller_id', user.id)
          .order('created_at', ascending: false);
      int amountFor(String status) => rows
          .where((row) => row['status'] == status)
          .fold<int>(0, (sum, row) =>
              sum + (int.tryParse((row['commission_amount_tzs'] ?? 0).toString()) ?? 0));
      final payable = amountFor('payable');
      final collected = amountFor('collected');
      final reversed = amountFor('reversed');
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(tr('My seller commission')),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(tr('Standard commission: 5% of item value; delivery fees are excluded. Super Seller members are exempt while their approved membership is active. Commission is recorded after order completion; cancelled, returned or refunded orders are reversed.')),
              const SizedBox(height: 16),
              Text('Payable: TZS ${money(payable)}', style: const TextStyle(fontWeight: FontWeight.w800, color: ink)),
              const SizedBox(height: 6),
              Text('Already collected: TZS ${money(collected)}'),
              const SizedBox(height: 6),
              Text('Reversed: TZS ${money(reversed)}'),
              const SizedBox(height: 10),
              Text('Recorded order items: ${rows.length}', style: const TextStyle(color: Colors.black54, fontSize: 12)),
            ],
          ),
          actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: Text(tr('Close')))],
        ),
      );
    } catch (e) {
      debugPrint('SokoLink seller commission summary unavailable: $e');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Commission records are not available yet. Please contact SokoLink support.')),
      );
    }
  }

  Widget _account() => SingleChildScrollView(child: Column(children:[
    _header(),
    Padding(padding:const EdgeInsets.symmetric(horizontal:20,vertical:8),child:SizedBox(width:double.infinity,child:OutlinedButton.icon(onPressed:_testServerConnection,icon:const Icon(Icons.network_check),label:Text(tr('Test server connection'))))),const SizedBox(height:30),const CircleAvatar(radius:38,backgroundColor:Color(0xFFE0EFE4),child:Icon(Icons.person,color:green,size:42)),
    const SizedBox(height:12),Text(tr('Welcome to SokoLink'),style:TextStyle(fontSize:21,fontWeight:FontWeight.w800,color:ink)),
    Padding(padding:const EdgeInsets.all(12),child:Text(!supabaseReady ? 'Online account service is not configured yet.' : Supabase.instance.client.auth.currentUser == null ? 'Sign in with your email address to place orders and manage your account.' : 'Signed in: ${Supabase.instance.client.auth.currentUser!.email ?? ''}',textAlign:TextAlign.center)),
    if (supabaseReady && Supabase.instance.client.auth.currentUser == null)
      Padding(padding:const EdgeInsets.symmetric(horizontal:20),child:SizedBox(width:double.infinity,child:FilledButton.icon(onPressed:_emailSignIn,icon:const Icon(Icons.email_outlined),label:Text(tr('Sign in with email'))))),
    if (supabaseReady && Supabase.instance.client.auth.currentUser != null)
      FutureBuilder<String>(
        future:_currentUserRole(),
        builder:(context,snapshot){
          final role=snapshot.data??'';
          if(role=='customer') return Padding(
            padding:const EdgeInsets.symmetric(horizontal:20,vertical:6),
            child:SizedBox(width:double.infinity,child:FilledButton.icon(
              onPressed:_requestSellerAccess,icon:const Icon(Icons.storefront_outlined),
              label:const Text('Become a seller • Request access'))));
          if(role=='seller') return Column(children:[
            Padding(padding:const EdgeInsets.symmetric(horizontal:20,vertical:6),child:SizedBox(width:double.infinity,child:OutlinedButton.icon(onPressed:_showMyCommissions,icon:const Icon(Icons.percent),label:const Text('My seller commission • 5%')))),
            Padding(padding:const EdgeInsets.symmetric(horizontal:20,vertical:4),child:SizedBox(width:double.infinity,child:FilledButton.icon(onPressed:_requestSuperSellerMembership,icon:const Icon(Icons.workspace_premium),label:const Text('Join Super Seller • from TZS 250,000')))),
          ]);
          if(['admin','owner'].contains(role)) return Padding(padding:const EdgeInsets.symmetric(horizontal:20,vertical:6),child:SizedBox(width:double.infinity,child:OutlinedButton.icon(onPressed:_showMyCommissions,icon:const Icon(Icons.percent),label:Text(tr('Seller commission ledger')))));
          return const SizedBox.shrink();
        },
      ),
    if (supabaseReady && Supabase.instance.client.auth.currentUser != null)
      Padding(
        padding: const EdgeInsets.symmetric(horizontal:20, vertical:4),
        child: OutlinedButton.icon(
          onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const SavedSearchesPage())),
          icon: const Icon(Icons.notifications_active_outlined),
          label: const Text('Manage saved searches'),
        ),
      ),
    if (supabaseReady && Supabase.instance.client.auth.currentUser != null)
      FutureBuilder<String>(
        future: _currentUserRole(),
        builder: (context, snapshot) => snapshot.data == 'seller'
          ? Padding(
              padding: const EdgeInsets.symmetric(horizontal:20, vertical:4),
              child: FilledButton.tonalIcon(
                onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const SellerAnalyticsPage())),
                icon: const Icon(Icons.analytics_outlined),
                label: const Text('Seller performance dashboard'),
              ),
            )
          : const SizedBox.shrink(),
      ),
    if (supabaseReady && Supabase.instance.client.auth.currentUser != null)
      Padding(
        padding: const EdgeInsets.symmetric(horizontal:20),
        child: OutlinedButton.icon(
          onPressed: _isSigningOut ? null : _signOut,
          icon: _isSigningOut
              ? const SizedBox(width:18,height:18,child:CircularProgressIndicator(strokeWidth:2))
              : const Icon(Icons.logout),
          label: Text(_isSigningOut ? 'Signing out…' : tr('Sign out')),
        ),
      ),
    if (supabaseReady && Supabase.instance.client.auth.currentUser != null)
    Padding(padding:const EdgeInsets.fromLTRB(20,18,20,6),child:Align(alignment:Alignment.centerLeft,child:Text(tr('Language'),style:const TextStyle(fontWeight:FontWeight.w800,color:ink)))),
    Padding(padding:const EdgeInsets.symmetric(horizontal:20),child:DropdownButtonFormField<String>(
      value:appLanguage,decoration:InputDecoration(filled:true,fillColor:Colors.white,border:OutlineInputBorder()),
      items:const [DropdownMenuItem(value:'en',child:Text('English')),DropdownMenuItem(value:'sw',child:Text('Kiswahili')),DropdownMenuItem(value:'fr',child:Text('Français')),DropdownMenuItem(value:'ar',child:Text('العربية'))],
      onChanged:(v){if(v!=null)_setLanguage(v);}
    )),
    Padding(padding:const EdgeInsets.fromLTRB(20,18,20,6),child:Align(alignment:Alignment.centerLeft,child:Text(tr('Choose your background'),style:const TextStyle(fontWeight:FontWeight.w800,color:ink)))),
    Padding(padding:const EdgeInsets.symmetric(horizontal:20),child:Wrap(spacing:8,runSpacing:8,children:[
      ChoiceChip(label:Text(tr('Classic Tanzania')),selected:backgroundStyle==0,onSelected:(_)=>_setBackground(0),avatar:const Icon(Icons.flag,color:green)),
      ChoiceChip(label:Text(tr('Green & Blue')),selected:backgroundStyle==1,onSelected:(_)=>_setBackground(1),avatar:const Icon(Icons.palette_outlined,color:flagBlue)),
      ChoiceChip(label:Text(tr('Soft Gradient')),selected:backgroundStyle==2,onSelected:(_)=>_setBackground(2),avatar:const Icon(Icons.gradient,color:gold)),
    ])),
    const ListTile(leading:Icon(Icons.business_outlined,color:green),title:Text('AUTOMAN BEY COMPANY LIMITED')),
    ListTile(leading:const Icon(Icons.location_on_outlined,color:green),title:Text(countryName)),
    const SizedBox(height:12),
    Padding(padding:const EdgeInsets.symmetric(horizontal:20,vertical:6),child:SizedBox(width:double.infinity,child:FilledButton.icon(onPressed:_sendFeedback,icon:const Icon(Icons.campaign_outlined),label:const Text('Complaints & Suggestions / شكاوى واقتراحات')))),
    Padding(padding:const EdgeInsets.symmetric(horizontal:20,vertical:4),child:SizedBox(width:double.infinity,child:OutlinedButton.icon(onPressed:_showFeedbackHistory,icon:const Icon(Icons.history),label:const Text('My reports & suggestions / سجل الشكاوى والاقتراحات')))),
    if (supabaseReady && Supabase.instance.client.auth.currentUser != null)
      FutureBuilder<bool>(
        future: _isCurrentUserSupport(),
        builder: (context, snapshot) => snapshot.data == true
          ? Padding(
              padding: const EdgeInsets.symmetric(horizontal:20, vertical:6),
              child: SizedBox(width:double.infinity,child:FilledButton.icon(
                onPressed:_showAdminFeedbackPanel,
                icon:const Icon(Icons.support_agent),
                label:Text(tr('Support: customer complaints inbox')),
              )),
            )
          : const SizedBox.shrink(),
      ),
    if (supabaseReady && Supabase.instance.client.auth.currentUser != null)
      FutureBuilder<bool>(
        future: _isCurrentUserOwner(),
        builder: (context, snapshot) => snapshot.data == true
          ? Padding(
              padding: const EdgeInsets.symmetric(horizontal:20, vertical:6),
              child: SizedBox(width:double.infinity,child:FilledButton.icon(
                onPressed:_showOwnerTeamPanel,
                icon:const Icon(Icons.manage_accounts_outlined),
                label:const Text('Owner: manage administrators & support'),
              )),
            )
          : const SizedBox.shrink(),
      ),
    if (supabaseReady && Supabase.instance.client.auth.currentUser != null)
      FutureBuilder<bool>(
        future: _isCurrentUserAdmin(),
        builder: (context, snapshot) => snapshot.data == true
          ? Column(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal:20, vertical:6),
                  child: SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: _showAdminFeedbackPanel,
                      icon: const Icon(Icons.admin_panel_settings_outlined),
                      label: Text(tr('Admin: manage customer reports')),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal:20, vertical:6),
                  child: SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: _showAdminSellerApplicationsPanel,
                      icon: const Icon(Icons.verified_user_outlined),
                      label: Text(tr('Admin: approve seller applications')),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal:20, vertical:6),
                  child: SizedBox(
                    width: double.infinity,
                    child: FilledButton.tonalIcon(
                      onPressed: _showAdminOrdersPanel,
                      icon: const Icon(Icons.receipt_long_outlined),
                      label: Text(tr('Admin: manage orders & sales')),
                    ),
                  ),
                ),
              ],
            )
          : const SizedBox.shrink(),
      ),
    if (supabaseReady && Supabase.instance.client.auth.currentUser != null)
      FutureBuilder<bool>(
        future: _isCurrentUserOwner(),
        builder: (context, snapshot) => snapshot.data == true
          ? Padding(
              padding: const EdgeInsets.symmetric(horizontal:20, vertical:6),
              child: SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: _showAdminCommissionPanel,
                  icon: const Icon(Icons.account_balance_wallet_outlined),
                  label: const Text('Owner: approve seller commission collection'),
                ),
              ),
            )
          : const SizedBox.shrink(),
      ),

    if (supabaseReady && Supabase.instance.client.auth.currentUser != null)
      FutureBuilder<String>(
        future:_currentUserRole(),
        builder:(context,snapshot)=>['seller','admin','owner'].contains(snapshot.data)
          ? Column(children:[
              Padding(padding:const EdgeInsets.symmetric(horizontal:20),child:SizedBox(width:double.infinity,child:FilledButton.icon(onPressed:_addProduct,icon:const Icon(Icons.add_box_outlined),label:Text(tr('Add a product'))))),
              Padding(padding:const EdgeInsets.symmetric(horizontal:20,vertical:8),child:SizedBox(width:double.infinity,child:OutlinedButton.icon(onPressed:()=>setState(()=>tab=0),icon:const Icon(Icons.storefront_outlined),label:Text('View my shop (${myProducts.length} products)')))),
              const Padding(padding:EdgeInsets.all(16),child:Text('Online products are shared with customers. Seller access is granted securely by the company.',textAlign:TextAlign.center,style:TextStyle(fontSize:11,color:Colors.black54))),
            ])
          : const SizedBox.shrink(),
      )
  ]));

  Future<String> _currentUserRole() async {
    if (!supabaseReady) return 'customer';
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) return 'customer';
    try {
      final profile = await Supabase.instance.client
          .from('profiles').select('role').eq('id', user.id).maybeSingle();
      return (profile?['role'] ?? 'customer').toString();
    } catch (e) {
      debugPrint('SokoLink role check: $e');
      return 'customer';
    }
  }

  Future<bool> _isCurrentUserAdmin() async {
    final role = await _currentUserRole();
    return role == 'owner' || role == 'admin';
  }

  Future<bool> _isCurrentUserOwner() async => await _currentUserRole() == 'owner';
  Future<bool> _isCurrentUserSupport() async => await _currentUserRole() == 'support';

  Future<void> _showOwnerTeamPanel() async {
    if (!await _isCurrentUserOwner()) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Owner access is required.')),
      );
      return;
    }
    if (!mounted) return;
    final email = TextEditingController();
    String role = 'support';
    await showModalBottomSheet<void>(
      context: context, isScrollControlled: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, setSheet) => SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(16,16,16,MediaQuery.of(sheetContext).viewInsets.bottom+16),
            child: Column(mainAxisSize: MainAxisSize.min,crossAxisAlignment: CrossAxisAlignment.start,children:[
              const Text('Owner • Team access',style:TextStyle(fontSize:20,fontWeight:FontWeight.w800,color:ink)),
              const SizedBox(height:8),
              const Text('Add an existing SokoLink account as an administrator or customer-support agent. The account must already have signed in once.'),
              const SizedBox(height:10),
              const Text('Current team',style:TextStyle(fontWeight:FontWeight.w800)),
              FutureBuilder<List<dynamic>>(
                future: Supabase.instance.client.rpc('owner_list_team_members'),
                builder:(context,snapshot){
                  if(snapshot.hasError) return Text('Team list unavailable: ${snapshot.error}',style:const TextStyle(fontSize:11,color:Colors.red));
                  if(!snapshot.hasData) return const Padding(padding:EdgeInsets.all(8),child:LinearProgressIndicator());
                  final members=snapshot.data!;
                  if(members.isEmpty) return const Text('No staff accounts yet.',style:TextStyle(fontSize:12));
                  return SizedBox(height:112,child:ListView.builder(
                    itemCount:members.length,
                    itemBuilder:(context,index){
                      final member=members[index] as Map;
                      return ListTile(
                        dense:true,contentPadding:EdgeInsets.zero,
                        leading:Icon(member['role']=='owner'?Icons.workspace_premium:member['role']=='admin'?Icons.admin_panel_settings:Icons.support_agent),
                        title:Text((member['user_email']??'').toString(),style:const TextStyle(fontSize:12)),
                        subtitle:Text((member['role']??'').toString().toUpperCase(),style:const TextStyle(fontSize:10)),
                        onTap:()=>setSheet(()=>email.text=(member['user_email']??'').toString()),
                      );
                    },
                  ));
                },
              ),
              const SizedBox(height:12),
              TextField(controller:email,keyboardType:TextInputType.emailAddress,decoration:InputDecoration(labelText:'Team member login email')),
              const SizedBox(height:8),
              DropdownButtonFormField<String>(value:role,decoration:InputDecoration(labelText:'Role'),items:[
                DropdownMenuItem(value:'support',child:Text(tr('Customer support'))),
                DropdownMenuItem(value:'admin',child:Text(tr('Administrator'))),
                DropdownMenuItem(value:'customer',child:Text(tr('Remove staff access'))),
              ],onChanged:(v)=>setSheet(()=>role=v??'support')),
              const SizedBox(height:12),
              SizedBox(width:double.infinity,child:FilledButton.icon(
                onPressed:() async {
                  final address=email.text.trim();
                  if(!address.contains('@')) { ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(tr('Enter a valid account email.')))); return; }
                  try {
                    await Supabase.instance.client.rpc('owner_set_staff_role',params:{'p_user_email':address,'p_role':role});
                    if(sheetContext.mounted) Navigator.pop(sheetContext);
                    if(mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(tr('Team permissions updated.'))));
                  } catch(e) {
                    if(mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Could not update team access: $e')));
                  }
                },
                icon:const Icon(Icons.shield_outlined),label:Text(tr('Save team permissions')),
              )),
              const SizedBox(height:6),
              const Text('Only the Owner can change staff roles. The Owner role cannot be assigned from this screen.',style:TextStyle(fontSize:11,color:Colors.black54)),
            ]),
          ),
        ),
      ),
    );
  }

  Future<void> _showAdminCommissionPanel() async {
    if (!await _isCurrentUserOwner()) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr('Only the company Owner can approve financial collection.'))),
      );
      return;
    }
    if (!mounted) return;

    Future<List<Map<String, dynamic>>> loadCommissions() => Supabase.instance.client
        .from('seller_commissions')
        .select('id,order_id,seller_id,gross_item_amount_tzs,commission_amount_tzs,status,created_at')
        .order('created_at', ascending: false)
        .limit(100);

    var commissionsFuture = loadCommissions();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, setSheet) => SafeArea(
          child: SizedBox(
            height: MediaQuery.of(sheetContext).size.height * .86,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Text('Seller commission reconciliation',
                          style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: ink)),
                      ),
                      IconButton(
                        tooltip: 'Refresh commissions',
                        onPressed: () => setSheet(() => commissionsFuture = loadCommissions()),
                        icon: const Icon(Icons.refresh),
                      ),
                    ],
                  ),
                  const Text(
                    'Record a commission as collected only after the company has actually received it. This does not transfer or collect money automatically.',
                    style: TextStyle(color: Colors.black54, fontSize: 12),
                  ),
                  const SizedBox(height: 12),
                  Expanded(
                    child: FutureBuilder<List<Map<String, dynamic>>>(
                      future: commissionsFuture,
                      builder: (context, snapshot) {
                        if (snapshot.connectionState == ConnectionState.waiting) {
                          return const Center(child: CircularProgressIndicator());
                        }
                        if (snapshot.hasError) {
                          return Center(child: Text('Could not load commissions: ${snapshot.error}'));
                        }
                        final rows = snapshot.data ?? [];
                        if (rows.isEmpty) return const Center(child: Text('No commission entries yet.'));
                        return ListView.separated(
                          itemCount: rows.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 8),
                          itemBuilder: (context, index) {
                            final row = rows[index];
                            final status = (row['status'] ?? 'payable').toString();
                            return Card(
                              child: Padding(
                                padding: const EdgeInsets.all(12),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text('Order: ${row['order_id']}',
                                      style: const TextStyle(fontWeight: FontWeight.w700)),
                                    Text('Seller ID: ${row['seller_id']}',
                                      style: const TextStyle(fontSize: 11, color: Colors.black54)),
                                    Text('Sale value: ${formatTzs(row['gross_item_amount_tzs'])}'),
                                    Text('5% commission: ${formatTzs(row['commission_amount_tzs'])}',
                                      style: const TextStyle(fontWeight: FontWeight.w800, color: ink)),
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      children: [
                                        Chip(label: Text(status)),
                                        if (status == 'payable')
                                          FilledButton.tonal(
                                            onPressed: () async {
                                              final reference = TextEditingController();
                                              final savedReference = await showDialog<String>(
                                                context: sheetContext,
                                                builder: (dialogContext) => AlertDialog(
                                                  title: const Text('Record commission collection'),
                                                  content: TextField(
                                                    controller: reference,
                                                    autofocus: true,
                                                    decoration: InputDecoration(
                                                      labelText: 'Receipt / transfer reference',
                                                      hintText: 'Required',
                                                    ),
                                                  ),
                                                  actions: [
                                                    TextButton(onPressed: () => Navigator.pop(dialogContext), child: Text(tr('Cancel'))),
                                                    FilledButton(
                                                      onPressed: () {
                                                        final value = reference.text.trim();
                                                        if (value.isNotEmpty) Navigator.pop(dialogContext, value);
                                                      },
                                                      child: const Text('Confirm received'),
                                                    ),
                                                  ],
                                                ),
                                              );
                                              reference.dispose();
                                              if (savedReference == null || savedReference.trim().isEmpty) return;
                                              try {
                                                final user = Supabase.instance.client.auth.currentUser;
                                                if (user == null) throw Exception('Sign in again to continue.');
                                                final updatedRows = await Supabase.instance.client
                                                    .from('seller_commissions')
                                                    .update({
                                                      'status': 'collected',
                                                      'settled_at': DateTime.now().toUtc().toIso8601String(),
                                                      'settlement_reference': savedReference.trim(),
                                                      'collected_by': user.id,
                                                    })
                                                    .eq('id', row['id'])
                                                    .eq('status', 'payable')
                                                    .select('id');
                                                if ((updatedRows as List).isEmpty) {
                                                  throw Exception('This commission was already reconciled or is no longer payable.');
                                                }
                                                if (!mounted || !sheetContext.mounted) return;
                                                setSheet(() => commissionsFuture = loadCommissions());
                                                ScaffoldMessenger.of(context).showSnackBar(
                                                  const SnackBar(content: Text('Commission collection recorded.')),
                                                );
                                              } catch (e) {
                                                if (mounted) ScaffoldMessenger.of(context).showSnackBar(
                                                  SnackBar(content: Text('Could not record collection: $e')),
                                                );
                                              }
                                            },
                                            child: const Text('Mark collected'),
                                          ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _showAdminOrdersPanel() async {
    if (!await _isCurrentUserAdmin()) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Admin access is required.')),
      );
      return;
    }
    if (!mounted) return;
    final ownerCanReviewPayments = await _isCurrentUserOwner();

    Future<List<Map<String, dynamic>>> loadOrders() => Supabase.instance.client
        .from('orders')
        .select('id,order_number,customer_name,customer_phone,delivery_address,total_tzs,status,payment_method,payment_status,payment_reference,created_at,order_items(product_name,quantity,line_total_tzs)')
        .order('created_at', ascending: false)
        .limit(100);

    var ordersFuture = loadOrders();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, setSheet) => SafeArea(
          child: SizedBox(
            height: MediaQuery.of(sheetContext).size.height * .88,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Text('Orders & sales management',
                          style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: ink)),
                      ),
                      IconButton(
                        tooltip: 'Refresh orders',
                        onPressed: () => setSheet(() => ordersFuture = loadOrders()),
                        icon: const Icon(Icons.refresh),
                      ),
                    ],
                  ),
                  const Text(
                    'Update delivery and sale status. Commission is recorded when an eligible order is completed.',
                    style: TextStyle(color: Colors.black54, fontSize: 12),
                  ),
                  const SizedBox(height: 12),
                  Expanded(
                    child: FutureBuilder<List<Map<String, dynamic>>>(
                      future: ordersFuture,
                      builder: (context, snapshot) {
                        if (snapshot.connectionState == ConnectionState.waiting) {
                          return const Center(child: CircularProgressIndicator());
                        }
                        if (snapshot.hasError) {
                          return Center(child: Text('Could not load orders: ${snapshot.error}'));
                        }
                        final rows = snapshot.data ?? [];
                        if (rows.isEmpty) return const Center(child: Text('No orders yet.'));
                        return ListView.separated(
                          itemCount: rows.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 8),
                          itemBuilder: (context, index) {
                            final row = rows[index];
                            final status = (row['status'] ?? 'pending').toString();
                            final items = (row['order_items'] as List? ?? [])
                                .map((item) => '${item['product_name'] ?? 'Item'} × ${item['quantity'] ?? 1}')
                                .join(', ');
                            final paymentMethod = (row['payment_method'] ?? 'cash_on_delivery').toString();
                            final paymentStatus = (row['payment_status'] ?? 'unpaid').toString();
                            final reference = (row['payment_reference'] ?? '').toString();
                            return Card(
                              child: Padding(
                                padding: const EdgeInsets.all(12),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Expanded(child: Text(
                                          (row['order_number'] ?? row['id']).toString(),
                                          style: const TextStyle(fontWeight: FontWeight.w800),
                                        )),
                                        Chip(label: Text(status.replaceAll('_', ' '))),
                                      ],
                                    ),
                                    Text('${row['customer_name'] ?? ''} • ${row['customer_phone'] ?? ''}'),
                                    Text((row['delivery_address'] ?? '').toString(),
                                      style: const TextStyle(color: Colors.black54, fontSize: 12)),
                                    const SizedBox(height: 5),
                                    Text('Items: $items'),
                                    Text('Total: ${formatTzs(row['total_tzs'] ?? 0)}',
                                      style: const TextStyle(fontWeight: FontWeight.w800, color: ink)),
                                    Text('Payment: $paymentMethod • $paymentStatus',
                                      style: const TextStyle(fontSize: 12, color: Colors.black54)),
                                    if (reference.isNotEmpty)
                                      Text('Reference: $reference',
                                        style: const TextStyle(fontSize: 12, color: Colors.black54)),
                                    if (paymentStatus == 'pending_review' && ownerCanReviewPayments)
                                      Align(
                                        alignment: Alignment.centerRight,
                                        child: TextButton.icon(
                                          onPressed: () async {
                                            final verified = await showDialog<bool>(
                                              context: sheetContext,
                                              builder: (dialogContext) => AlertDialog(
                                                title: const Text('Review manual payment'),
                                                content: Text('Have you checked the payment in the company account and confirmed this reference?\n\n$reference'),
                                                actions: [
                                                  TextButton(
                                                    onPressed: () => Navigator.pop(dialogContext, false),
                                                    child: const Text('Mark not received'),
                                                  ),
                                                  FilledButton(
                                                    onPressed: () => Navigator.pop(dialogContext, true),
                                                    child: const Text('Confirm received'),
                                                  ),
                                                ],
                                              ),
                                            );
                                            if (verified == null) return;
                                            try {
                                              await Supabase.instance.client.rpc(
                                                'admin_review_order_payment',
                                                params: {'p_order_id': row['id'], 'p_mark_paid': verified},
                                              );
                                              if (!mounted || !sheetContext.mounted) return;
                                              setSheet(() => ordersFuture = loadOrders());
                                              ScaffoldMessenger.of(context).showSnackBar(
                                                SnackBar(content: Text(verified ? 'Payment verified.' : 'Payment marked as not received.')),
                                              );
                                            } catch (e) {
                                              if (mounted) ScaffoldMessenger.of(context).showSnackBar(
                                                SnackBar(content: Text('Could not review payment: $e')),
                                              );
                                            }
                                          },
                                          icon: const Icon(Icons.verified_outlined),
                                          label: const Text('Review payment reference'),
                                        ),
                                      ),
                                    const SizedBox(height: 8),
                                    Align(
                                      alignment: Alignment.centerRight,
                                      child: OutlinedButton.icon(
                                        onPressed: () async {
                                          var nextStatus = status;
                                          final selected = await showDialog<String>(
                                            context: sheetContext,
                                            builder: (dialogContext) => StatefulBuilder(
                                              builder: (dialogContext, setDialog) => AlertDialog(
                                                title: const Text('Update order status'),
                                                content: DropdownButtonFormField<String>(
                                                  value: nextStatus,
                                                  decoration: InputDecoration(labelText: 'New status'),
                                                  items: [
                                                    if (status == 'awaiting_payment')
                                                      const DropdownMenuItem(value: 'awaiting_payment', child: Text('Awaiting payment')),
                                                    const DropdownMenuItem(value: 'pending', child: Text('Pending')),
                                                    const DropdownMenuItem(value: 'confirmed', child: Text('Confirmed')),
                                                    const DropdownMenuItem(value: 'preparing', child: Text('Preparing')),
                                                    const DropdownMenuItem(value: 'out_for_delivery', child: Text('Out for delivery')),
                                                    const DropdownMenuItem(value: 'completed', child: Text('Completed')),
                                                    const DropdownMenuItem(value: 'cancelled', child: Text('Cancelled')),
                                                    const DropdownMenuItem(value: 'returned', child: Text('Returned')),
                                                    const DropdownMenuItem(value: 'refunded', child: Text('Refunded')),
                                                  ],
                                                  onChanged: (value) => setDialog(() => nextStatus = value ?? status),
                                                ),
                                                actions: [
                                                  TextButton(onPressed: () => Navigator.pop(dialogContext), child: Text(tr('Cancel'))),
                                                  FilledButton(onPressed: () => Navigator.pop(dialogContext, nextStatus), child: Text(tr('Save'))),
                                                ],
                                              ),
                                            ),
                                          );
                                          if (selected == null || selected == status) return;
                                          try {
                                            await Supabase.instance.client.rpc(
                                              'admin_update_order_status',
                                              params: {'p_order_id': row['id'], 'p_new_status': selected},
                                            );
                                            if (!mounted || !sheetContext.mounted) return;
                                            setSheet(() => ordersFuture = loadOrders());
                                            ScaffoldMessenger.of(context).showSnackBar(
                                              const SnackBar(content: Text('Order status updated.')),
                                            );
                                          } catch (e) {
                                            if (mounted) ScaffoldMessenger.of(context).showSnackBar(
                                              SnackBar(content: Text('Could not update order: $e')),
                                            );
                                          }
                                        },
                                        icon: const Icon(Icons.edit_outlined),
                                        label: Text(tr('Update status')),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _showAdminFeedbackPanel() async {
    final role = await _currentUserRole();
    if (!['owner','admin','support'].contains(role)) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Support or administrator access is required.')),
      );
      return;
    }
    if (!mounted) return;
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, setSheet) => SafeArea(
          child: SizedBox(
            height: MediaQuery.of(sheetContext).size.height * .88,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Customer complaints & suggestions',
                    style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: ink)),
                  const SizedBox(height: 6),
                  const Text('Review reports, update their status, and send a reply to the customer.',
                    style: TextStyle(color: Colors.black54, fontSize: 12)),
                  const SizedBox(height: 12),
                  Expanded(
                    child: FutureBuilder<List<Map<String, dynamic>>>(
                      future: Supabase.instance.client
                        .from('customer_feedback')
                        .select('id,user_id,type,subject,details,status,admin_reply,created_at')
                        .order('created_at', ascending: false)
                        .limit(100),
                      builder: (context, snapshot) {
                        if (snapshot.connectionState == ConnectionState.waiting) {
                          return const Center(child: CircularProgressIndicator());
                        }
                        if (snapshot.hasError) {
                          return Center(child: Text('Could not load reports: ${snapshot.error}'));
                        }
                        final rows = snapshot.data ?? [];
                        if (rows.isEmpty) return const Center(child: Text('No customer reports yet.'));
                        return ListView.separated(
                          itemCount: rows.length,
                          separatorBuilder: (_, __) => const Divider(height: 20),
                          itemBuilder: (context, index) {
                            final row = rows[index];
                            final status = (row['status'] ?? 'received').toString();
                            final type = (row['type'] ?? 'other').toString().replaceAll('_', ' ');
                            final created = DateTime.tryParse((row['created_at'] ?? '').toString());
                            return Card(
                              child: Padding(
                                padding: const EdgeInsets.all(12),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(children: [
                                      Expanded(child: Text((row['subject'] ?? '').toString(),
                                        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15))),
                                      Chip(label: Text(status.replaceAll('_', ' '))),
                                    ]),
                                    Text('${type.toUpperCase()} • Customer ID: ${row['user_id']}',
                                      style: const TextStyle(fontSize: 10, color: Colors.black54)),
                                    if (created != null)
                                      Text(created.toLocal().toString().substring(0, 16),
                                        style: const TextStyle(fontSize: 11, color: Colors.black54)),
                                    const SizedBox(height: 8),
                                    Text((row['details'] ?? '').toString()),
                                    if ((row['admin_reply'] ?? '').toString().trim().isNotEmpty) ...[
                                      const SizedBox(height: 8),
                                      Text('Previous reply: ${row['admin_reply']}',
                                        style: const TextStyle(color: green, fontWeight: FontWeight.w600)),
                                    ],
                                    const SizedBox(height: 8),
                                    Align(
                                      alignment: Alignment.centerRight,
                                      child: FilledButton.tonalIcon(
                                        onPressed: () async {
                                          final reply = TextEditingController(text: (row['admin_reply'] ?? '').toString());
                                          String nextStatus = status;
                                          final form = GlobalKey<FormState>();
                                          final saved = await showDialog<bool>(
                                            context: sheetContext,
                                            builder: (dialogContext) => StatefulBuilder(
                                              builder: (dialogContext, setDialog) => AlertDialog(
                                                title: const Text('Update customer report'),
                                                content: Form(
                                                  key: form,
                                                  child: Column(
                                                    mainAxisSize: MainAxisSize.min,
                                                    children: [
                                                      DropdownButtonFormField<String>(
                                                        value: nextStatus,
                                                        decoration: InputDecoration(labelText: 'Status'),
                                                        items: const [
                                                          DropdownMenuItem(value: 'received', child: Text('Received')),
                                                          DropdownMenuItem(value: 'under_review', child: Text('Under review')),
                                                          DropdownMenuItem(value: 'in_progress', child: Text('In progress')),
                                                          DropdownMenuItem(value: 'resolved', child: Text('Resolved')),
                                                          DropdownMenuItem(value: 'closed', child: Text('Closed')),
                                                        ],
                                                        onChanged: (value) => setDialog(() => nextStatus = value ?? 'received'),
                                                      ),
                                                      const SizedBox(height: 12),
                                                      TextFormField(
                                                        controller: reply,
                                                        maxLines: 4,
                                                        decoration: InputDecoration(labelText: 'Reply to customer'),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                                actions: [
                                                  TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: Text(tr('Cancel'))),
                                                  FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Save update')),
                                                ],
                                              ),
                                            ),
                                          );
                                          if (saved != true) return;
                                          try {
                                            await Supabase.instance.client
                                              .from('customer_feedback')
                                              .update({
                                                'status': nextStatus,
                                                'admin_reply': reply.text.trim().isEmpty ? null : reply.text.trim(),
                                                'updated_at': DateTime.now().toUtc().toIso8601String(),
                                              })
                                              .eq('id', row['id']);
                                            if (sheetContext.mounted) {
                                              setSheet(() {});
                                              ScaffoldMessenger.of(context).showSnackBar(
                                                const SnackBar(content: Text('Customer report updated.')),
                                              );
                                            }
                                          } catch (e) {
                                            if (mounted) ScaffoldMessenger.of(context).showSnackBar(
                                              SnackBar(content: Text('Update failed. Check that the latest feedback SQL migrations are applied.')),
                                            );
                                          } finally {
                                            reply.dispose();
                                          }
                                        },
                                        icon: const Icon(Icons.edit_outlined),
                                        label: Text(tr('Review / reply')),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _sendFeedback() async {
    final user = supabaseReady ? Supabase.instance.client.auth.currentUser : null;
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please sign in with email before sending a report or suggestion.')));
      return;
    }
    String kind = 'complaint';
    final subject = TextEditingController();
    final details = TextEditingController();
    final form = GlobalKey<FormState>();
    await showDialog(context: context, builder: (dialogContext) => StatefulBuilder(builder: (dialogContext, setDialog) => AlertDialog(
      title: const Text('Complaints & Suggestions'),
      content: Form(key: form, child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
        DropdownButtonFormField<String>(
          value: kind,
          decoration: InputDecoration(labelText: 'Report type'),
          items: const [
            DropdownMenuItem(value: 'complaint', child: Text('Complaint / شكوى')),
            DropdownMenuItem(value: 'suggestion', child: Text('Suggestion / اقتراح')),
            DropdownMenuItem(value: 'service_issue', child: Text('Service issue / قصور في الخدمة')),
            DropdownMenuItem(value: 'other', child: Text('Other / أخرى')),
          ],
          onChanged: (v) => setDialog(() => kind = v ?? 'complaint'),
        ),
        TextFormField(controller: subject, decoration: InputDecoration(labelText: 'Subject / عنوان البلاغ'), validator: (v) => v == null || v.trim().isEmpty ? 'Please enter a subject' : null),
        TextFormField(controller: details, maxLines: 5, decoration: InputDecoration(labelText: 'Details / التفاصيل'), validator: (v) => v == null || v.trim().length < 10 ? 'Please add more details (at least 10 characters)' : null),
      ]))),
      actions: [
        TextButton(onPressed: () => Navigator.pop(dialogContext), child: Text(tr('Cancel'))),
        FilledButton.icon(onPressed: () async {
          if (!form.currentState!.validate()) return;
          try {
            await Supabase.instance.client.from('customer_feedback').insert({
              'user_id': user.id,
              'type': kind,
              'subject': subject.text.trim(),
              'details': details.text.trim(),
              'status': 'received',
            });
            if (dialogContext.mounted) Navigator.pop(dialogContext);
            if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Your report was submitted. You can follow it in your report history.')));
          } catch (e) {
            if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Could not submit. Please try again after the feedback database update is applied.')));
          }
        }, icon: const Icon(Icons.send), label: Text(tr('Send'))),
      ],
    )));
  }

  Future<void> _showFeedbackHistory() async {
    final user = supabaseReady ? Supabase.instance.client.auth.currentUser : null;
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please sign in with email to view your report history.')));
      return;
    }
    await showModalBottomSheet(context: context, isScrollControlled: true, builder: (sheetContext) => SafeArea(
      child: SizedBox(height: MediaQuery.of(sheetContext).size.height * .75, child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('My reports & suggestions', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: ink)),
          const SizedBox(height: 12),
          Expanded(child: FutureBuilder<List<Map<String, dynamic>>>(
            future: Supabase.instance.client.from('customer_feedback').select('id,type,subject,details,status,created_at,admin_reply').eq('user_id', user.id).order('created_at', ascending: false).limit(50),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
              if (snapshot.hasError) return Center(child: Text(tr('Could not load history. Apply the feedback database update and try again.')));
              final rows = snapshot.data ?? [];
              if (rows.isEmpty) return const Center(child: Text('No reports or suggestions yet.'));
              return ListView.separated(itemCount: rows.length, separatorBuilder: (_, __) => const Divider(), itemBuilder: (context, i) {
                final row = rows[i];
                final type = (row['type'] ?? '').toString();
                final status = (row['status'] ?? 'received').toString();
                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(type == 'suggestion' ? Icons.lightbulb_outline : Icons.report_problem_outlined, color: green),
                  title: Text((row['subject'] ?? '').toString(), style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text('${type.replaceAll('_', ' ')} • ${row['details'] ?? ''}${row['admin_reply'] == null ? '' : '\nReply: ${row['admin_reply']}'}'),
                  trailing: Chip(label: Text(status)),
                );
              });
            },
          )),
        ]),
      )),
    ));
  }

  Future<void> _showAdminSellerApplicationsPanel() async {
    if (!await _isCurrentUserAdmin()) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Admin access is required.')),
      );
      return;
    }
    if (!mounted) return;
    Future<List<Map<String, dynamic>>> loadApplications() => Supabase.instance.client
        .from('seller_applications')
        .select('id,user_id,business_name,contact_phone,location,status,admin_note,created_at,reviewed_at')
        .eq('status', 'pending')
        .order('created_at', ascending: false)
        .limit(100);
    var applicationsFuture = loadApplications();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, setSheet) => SafeArea(
          child: SizedBox(
            height: MediaQuery.of(sheetContext).size.height * .88,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    const Expanded(child: Text('Seller applications',
                      style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: ink))),
                    IconButton(
                      tooltip: 'Refresh applications',
                      onPressed: () => setSheet(() => applicationsFuture = loadApplications()),
                      icon: const Icon(Icons.refresh),
                    ),
                  ]),
                  const Text('Approve genuine sellers here. Approval automatically grants seller access.',
                    style: TextStyle(fontSize: 12, color: Colors.black54)),
                  const SizedBox(height: 12),
                  Expanded(child: FutureBuilder<List<Map<String, dynamic>>>(
                    future: applicationsFuture,
                    builder: (context, snapshot) {
                      if (snapshot.connectionState == ConnectionState.waiting) {
                        return const Center(child: CircularProgressIndicator());
                      }
                      if (snapshot.hasError) {
                        return Center(child: Text('Could not load seller applications: ${snapshot.error}'));
                      }
                      final rows = snapshot.data ?? [];
                      if (rows.isEmpty) return const Center(child: Text('No seller applications yet.'));
                      return ListView.separated(
                        itemCount: rows.length,
                        separatorBuilder: (_, __) => const Divider(height: 18),
                        itemBuilder: (context, index) {
                          final row = rows[index];
                          final status = (row['status'] ?? 'pending').toString();
                          return Card(child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Row(children: [
                                Expanded(child: Text((row['business_name'] ?? 'Seller').toString(),
                                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16))),
                                Chip(label: Text(status.toUpperCase())),
                              ]),
                              Text('Phone: ${row['contact_phone'] ?? ''}'),
                              Text('Area: ${row['location'] ?? ''}'),
                              SelectableText('Account ID: ${row['user_id'] ?? ''}',
                                style: const TextStyle(fontSize: 10, color: Colors.black54)),
                              if ((row['admin_note'] ?? '').toString().isNotEmpty)
                                Text('Admin note: ${row['admin_note']}'),
                              if (status == 'pending') ...[
                                const SizedBox(height: 10),
                                Row(children: [
                                  Expanded(child: OutlinedButton(
                                    onPressed: () async {
                                      try {
                                        await Supabase.instance.client.from('seller_applications')
                                          .update({'status': 'rejected', 'reviewed_at': DateTime.now().toUtc().toIso8601String()})
                                          .eq('id', row['id']);
                                        setSheet(() => applicationsFuture = loadApplications());
                                      } catch (e) {
                                        if (mounted) ScaffoldMessenger.of(context).showSnackBar(
                                          SnackBar(content: Text('Could not reject application: $e')));
                                      }
                                    },
                                    child: const Text('Reject'),
                                  )),
                                  const SizedBox(width: 8),
                                  Expanded(child: FilledButton.icon(
                                    onPressed: () async {
                                      try {
                                        await Supabase.instance.client.from('seller_applications')
                                          .update({'status': 'approved', 'reviewed_at': DateTime.now().toUtc().toIso8601String()})
                                          .eq('id', row['id']);
                                        setSheet(() => applicationsFuture = loadApplications());
                                        if (mounted) ScaffoldMessenger.of(context).showSnackBar(
                                          const SnackBar(content: Text('Seller approved. Seller access is now enabled.')));
                                      } catch (e) {
                                        if (mounted) ScaffoldMessenger.of(context).showSnackBar(
                                          SnackBar(content: Text('Could not approve seller: $e')));
                                      }
                                    },
                                    icon: const Icon(Icons.check_circle_outline),
                                    label: Text(tr('Approve seller')),
                                  )),
                                ]),
                              ],
                            ]),
                          ));
                        },
                      );
                    },
                  )),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _requestSellerAccess() async {
    final user = supabaseReady ? Supabase.instance.client.auth.currentUser : null;
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Sign in with your email before requesting seller access.')));
      return;
    }
    final business = TextEditingController();
    final phone = TextEditingController();
    final area = TextEditingController();
    final form = GlobalKey<FormState>();
    await showDialog(context: context, builder: (dialogContext) => AlertDialog(
      title: const Text('Become a SokoLink seller'),
      content: Form(key: form, child: SingleChildScrollView(child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('Send your details. The SokoLink team will review your request before seller access is granted.'),
          const SizedBox(height: 12),
          TextFormField(controller: business, decoration: InputDecoration(labelText: 'Name / business name'), validator: (v) => v == null || v.trim().isEmpty ? 'Enter your name or business name' : null),
          TextFormField(controller: phone, keyboardType: TextInputType.phone, decoration: InputDecoration(labelText: 'Contact phone'), validator: (v) => v == null || v.trim().length < 8 ? 'Enter a valid phone number' : null),
          TextFormField(controller: area, decoration: InputDecoration(labelText: 'City / area'), validator: (v) => v == null || v.trim().isEmpty ? 'Enter your area' : null),
        ],
      ))),
      actions: [
        TextButton(onPressed: () => Navigator.pop(dialogContext), child: Text(tr('Cancel'))),
        FilledButton(onPressed: () async {
          if (!form.currentState!.validate()) return;
          try {
            final client = Supabase.instance.client;
            final previous = await client.from('seller_applications').select('status').eq('user_id', user.id).maybeSingle();
            if (previous != null) {
              if (dialogContext.mounted) Navigator.pop(dialogContext);
              final status = (previous['status'] ?? 'pending').toString();
              if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(status == 'approved' ? 'Seller access is already approved.' : status == 'rejected' ? 'Your request was declined. Please contact support.' : 'Your seller request is awaiting review.')));
              return;
            }
            await client.from('seller_applications').insert({
              'user_id': user.id,
              'business_name': business.text.trim(),
              'contact_phone': phone.text.trim(),
              'location': area.text.trim(),
            });
            if (dialogContext.mounted) Navigator.pop(dialogContext);
            if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Seller request submitted for review.')));
          } catch (e) {
            if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not submit seller request. Please try again after the seller database update is applied.')));
          }
        }, child: const Text('Submit request')),
      ],
    ));
  }

  Future<void> _testServerConnection() async {
    if (supabaseUrl.isEmpty || supabaseAnonKey.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Supabase URL or public key is missing from this build.')));
      return;
    }
    showDialog(context:context,barrierDismissible:false,builder:(ctx)=>const AlertDialog(
      content:Row(children:[CircularProgressIndicator(),SizedBox(width:16),Expanded(child:Text('Testing internet, Supabase, and authentication service...'))]),
    ));
    final client=HttpClient()..connectionTimeout=const Duration(seconds:12);
    final results=<String>[];
    Future<void> check(String label, Uri uri, {bool withApiKey=false}) async {
      try {
        final addresses=await InternetAddress.lookup(uri.host).timeout(const Duration(seconds:12));
        final ips=addresses.map((a)=>a.address).join(', ');
        final request=await client.getUrl(uri).timeout(const Duration(seconds:12));
        if(withApiKey) request.headers.set('apikey',supabaseAnonKey);
        final response=await request.close().timeout(const Duration(seconds:15));
        final body=await response.transform(utf8.decoder).join().timeout(const Duration(seconds:8));
        results.add('$label: HTTP ${response.statusCode}\nIP: $ips\nResponse: ${body.length>250?body.substring(0,250):body}');
      } catch(e) {
        results.add('$label: FAILED\n${e.runtimeType}: $e');
      }
    }
    await check('General internet (example.com)',Uri.parse('https://example.com'));
    await check('Supabase server root',Uri.parse(supabaseUrl));
    final authSettingsUri=Uri.parse(supabaseUrl.replaceFirst(RegExp(r'/+$'), '') + '/auth/v1/settings');
    await check('Supabase Auth service + public API key',authSettingsUri,withApiKey:true);
    client.close(force:true);
    if(!mounted) return;
    Navigator.of(context,rootNavigator:true).pop();
    await showDialog(context:context,builder:(ctx)=>AlertDialog(
      title:const Text('SokoLink connection test'),
      content:SingleChildScrollView(child:SelectableText(results.join('\n\n'))),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:Text(tr('Close')))],
    ));
  }

  Future<void> _emailSignIn() async {
    final email = TextEditingController();
    final password = TextEditingController();
    final form = GlobalKey<FormState>();
    bool createAccount = false;
    bool busy = false;
    await showDialog(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setDialog)=>AlertDialog(
      title:Text(createAccount ? 'Create your SokoLink account' : 'Sign in to SokoLink'),
      content:Form(key:form,child:Column(mainAxisSize:MainAxisSize.min,children:[
        TextFormField(controller:email,keyboardType:TextInputType.emailAddress,autofillHints:const [AutofillHints.email],decoration:InputDecoration(labelText:'Email address',hintText:'name@example.com'),validator:(v)=>v==null||!v.trim().contains('@')?'Enter a valid email address':null),
        const SizedBox(height:12),
        TextFormField(controller:password,obscureText:true,autofillHints:const [AutofillHints.password],decoration:InputDecoration(labelText:'Password'),validator:(v)=>v==null||v.length<6?'Use at least 6 characters':null),
        const SizedBox(height:10),
        TextButton(onPressed:busy?null:()=>setDialog(()=>createAccount=!createAccount),child:Text(createAccount?'Already have an account? Sign in':'New to SokoLink? Create an account'))
      ])),
      actions:[TextButton(onPressed:busy?null:()=>Navigator.pop(ctx),child:Text(tr('Cancel'))),FilledButton(onPressed:busy?null:() async {
        if(!form.currentState!.validate()) return;
        setDialog(()=>busy=true);
        try {
          if(createAccount) {
            final response = await Supabase.instance.client.auth.signUp(email:email.text.trim(),password:password.text, emailRedirectTo:'sokolink://login-callback/');
            _roleFuture=null;
            if(ctx.mounted) Navigator.pop(ctx);
            if(mounted) {
              await _loadOnlineProducts();
              await _loadOnlineOrders();
              setState((){});
              final needsEmailConfirmation = response.session == null;
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(needsEmailConfirmation?'Account created. Check your email to confirm it, then sign in.':'Your SokoLink account has been created and you are signed in.')));
            }
          } else {
            await Supabase.instance.client.auth.signInWithPassword(email:email.text.trim(),password:password.text);
            _roleFuture=null;
            if(ctx.mounted) Navigator.pop(ctx);
            if(mounted) { await _loadOnlineProducts(); await _loadOnlineOrders(); setState((){}); ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('You are signed in to SokoLink.'))); }
          }
        } catch(e) {
          setDialog(()=>busy=false);
          if(mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Account sign-in failed: $e')));
        }
      },child:Text(busy?'Please wait...':createAccount?'Create account':'Sign in'))]
    )));
  }

  Future<void> _addProduct() async {
    final name=TextEditingController(),price=TextEditingController(),description=TextEditingController();
    String location=defaultCity;
    String category='Phones & Tablets',condition='Used - Good condition';
    final photos=<XFile>[]; XFile? video;
    final picker=ImagePicker(); final form=GlobalKey<FormState>();
    bool publishing=false;
    String publishStatus='Preparing your listing...';
    await showDialog(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setDialog)=>AlertDialog(
      title:const Text('Create a used-item listing'),
      content:Form(key:form,child:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
        if(publishing) Padding(padding:const EdgeInsets.only(bottom:12),child:Row(children:[const SizedBox(width:20,height:20,child:CircularProgressIndicator(strokeWidth:2)),const SizedBox(width:10),Expanded(child:Text(publishStatus,style:const TextStyle(fontSize:13,fontWeight:FontWeight.w600)))])),
        OutlinedButton.icon(onPressed:publishing?null:() async {final files=await picker.pickMultiImage(imageQuality:82,maxWidth:1600);if(files.isNotEmpty)setDialog(()=>photos.addAll(files.take(10-photos.length)));},icon:const Icon(Icons.add_photo_alternate_outlined),label:Text('Add photos (${photos.length}/10)')),
        if(photos.isNotEmpty) SizedBox(height:90,child:ListView(scrollDirection:Axis.horizontal,children:List.generate(photos.length,(i)=>Padding(padding:const EdgeInsets.only(right:8),child:Stack(children:[ClipRRect(borderRadius:BorderRadius.circular(10),child:Image.file(File(photos[i].path),width:82,height:82,fit:BoxFit.cover)),Positioned(right:0,top:0,child:InkWell(onTap:publishing?null:()=>setDialog(()=>photos.removeAt(i)),child:const CircleAvatar(radius:11,backgroundColor:Colors.black54,child:Icon(Icons.close,size:14,color:Colors.white))))]))))),
        OutlinedButton.icon(onPressed:publishing?null:() async {final f=await picker.pickVideo(source:ImageSource.gallery,maxDuration:const Duration(seconds:60));if(f!=null)setDialog(()=>video=f);},icon:const Icon(Icons.video_library_outlined),label:Text(video==null?'Add video (up to 60 seconds)':'Video selected • change video')),
        if(video!=null) Text(video!.name,style:const TextStyle(fontSize:11,color:green)),
        TextFormField(controller:name,enabled:!publishing,decoration:InputDecoration(labelText:'Item title'),validator:(v)=>v==null||v.trim().isEmpty?'Enter item title':null),
        TextFormField(controller:price,enabled:!publishing,keyboardType:TextInputType.number,inputFormatters:[ThousandsSeparatorInputFormatter()],decoration:InputDecoration(labelText:'Price (TZS)'),validator:(v)=>v==null||int.tryParse(v.replaceAll(',','').trim())==null?'Enter valid price':null),
        DropdownButtonFormField<String>(value:location,decoration:InputDecoration(labelText:'Region'),isExpanded:true,items:regions.map((v)=>DropdownMenuItem(value:v,child:Text(v))).toList(),onChanged:publishing?null:(v)=>setDialog(()=>location=v??'Dar es Salaam')),
        TextFormField(controller:description,enabled:!publishing,maxLines:3,decoration:InputDecoration(labelText:'Description')),
        const SizedBox(height:8),DropdownButtonFormField<String>(value:condition,decoration:InputDecoration(labelText:'Item condition'),items:['New','Used - Like new','Used - Excellent condition','Used - Good condition','Used - Fair condition','Needs repair'].map((v)=>DropdownMenuItem(value:v,child:Text(v))).toList(),onChanged:publishing?null:(v)=>setDialog(()=>condition=v??'Used - Good condition')),
        DropdownButtonFormField<String>(value:category,decoration:InputDecoration(labelText:'Category'),isExpanded:true,items:cats.where((v)=>v!='All').map((v)=>DropdownMenuItem(value:v,child:Text(v))).toList(),onChanged:publishing?null:(v)=>setDialog(()=>category=v??'Other')),
      ]))),
      actions:[TextButton(onPressed:publishing?null:()=>Navigator.pop(ctx),child:Text(tr('Cancel'))),FilledButton(onPressed:publishing?null:() async {
        if(!form.currentState!.validate())return;
        if(photos.isEmpty){ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('At least one real item photo is required.')));return;}
        final amount=int.parse(price.text.replaceAll(',','').trim());
        final user=supabaseReady?Supabase.instance.client.auth.currentUser:null;
        if(supabaseReady&&user==null){ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Sign in first to publish a listing.')));return;}
        setDialog(() { publishing=true; publishStatus='Checking seller access...'; });
        try{
          if(supabaseReady){
            final profile=await Supabase.instance.client.from('profiles').select('role').eq('id',user!.id).maybeSingle();
            if(profile==null||!['seller','admin','owner'].contains(profile['role'])){
              setDialog(() { publishing=false; publishStatus='Preparing your listing...'; });
              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Seller access has not yet been approved.')));
              return;
            }
            final urls=<String>[];
            for(var i=0;i<photos.length;i++){
              setDialog(()=>publishStatus='Uploading photo ${i+1} of ${photos.length}...');
              final photo=photos[i];
              final ext=photo.path.split('.').last.toLowerCase();
              final path='${user.id}/${DateTime.now().microsecondsSinceEpoch}.$ext';
              await Supabase.instance.client.storage.from('sokotena-products').uploadBinary(path,await File(photo.path).readAsBytes());
              urls.add(Supabase.instance.client.storage.from('sokotena-products').getPublicUrl(path));
            }
            String? videoUrl;
            if(video!=null){
              setDialog(()=>publishStatus='Uploading your video...');
              final ext=video!.path.split('.').last.toLowerCase();
              final path='${user.id}/videos/${DateTime.now().microsecondsSinceEpoch}.$ext';
              await Supabase.instance.client.storage.from('sokotena-products').uploadBinary(path,await File(video!.path).readAsBytes(),fileOptions:FileOptions(contentType:ext=='mov'?'video/quicktime':'video/mp4'));
              videoUrl=Supabase.instance.client.storage.from('sokotena-products').getPublicUrl(path);
            }
            setDialog(()=>publishStatus='Publishing your listing...');
            final row=await Supabase.instance.client.from('products').insert({'seller_id':user.id,'name':name.text.trim(),'category':category,'description':description.text.trim(),'price_tzs':amount,'price_amount':amount,'price_currency':currencyCode,'country_code':countryCode,'location':location,'image_url':urls.first,'image_urls':urls,'video_url':videoUrl,'condition':condition,'emoji':'🛍️','is_active':true}).select().single();
            final product=Product(row['id'].toString(),row['name'],row['category'],row['emoji'],row['price_amount'].toString(),row['location'],row['description'],imageUrl:urls.first,imageUrls:urls,videoUrl:videoUrl,condition:condition);
            setState(()=>myProducts.insert(0,product));
          }else{
            setDialog(()=>publishStatus='Saving photos on this phone...');
            final paths=await Future.wait(photos.map(_persistPickedImage));
            final product=Product('user-${DateTime.now().microsecondsSinceEpoch}',name.text.trim(),category,'🛍️',amount.toString(),location,description.text.trim(),imagePath:paths.first,imagePaths:paths,videoUrl:video?.path,condition:condition);
            setState(()=>myProducts.insert(0,product));await _saveProducts();
          }
        }catch(e){
          setDialog(() { publishing=false; publishStatus='Preparing your listing...'; });
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Publishing failed: $e')));
          return;
        }
        if(ctx.mounted)Navigator.pop(ctx);
        if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(supabaseReady?'Listing published.':'Listing saved on this phone only.')));
      },child:publishing?const SizedBox(width:20,height:20,child:CircularProgressIndicator(strokeWidth:2)):const Text('Publish listing'))]
    )));
  }}Search saved. We will notify you when a matching listing is published.')));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Could not save this search. It may already exist or the service is unavailable.')));
    }
  }

  Future<void> _shareProduct(Product p) async {
    if (p.id.isEmpty || p.id.startsWith('user-')) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Only online listings can be shared with a product link.')));
      return;
    }
    final remote = p.imageUrls.isNotEmpty ? p.imageUrls : (p.imageUrl == null ? <String>[] : [p.imageUrl!]);
    final local = p.imagePaths.isNotEmpty ? p.imagePaths : (p.imagePath == null ? <String>[] : [p.imagePath!]);
    final link = 'sokolink://product/${p.id}';
    final imageLine = remote.isNotEmpty ? '\nPhoto: ${remote.first}' : '';
    final text = '${p.name}\nTZS ${money(priceOf(p))} • ${p.location}\n${p.description}\nOpen in SokoLink: $link$imageLine';
    final files = <XFile>[];
    try {
      if (local.isNotEmpty && await File(local.first).exists()) {
        files.add(XFile(local.first));
      } else if (remote.isNotEmpty) {
        final client = HttpClient()..connectionTimeout = const Duration(seconds: 10);
        try {
          final request = await client.getUrl(Uri.parse(remote.first)).timeout(const Duration(seconds: 12));
          final response = await request.close().timeout(const Duration(seconds: 15));
          if (response.statusCode == 200) {
            final bytes = await response.fold<List<int>>(<int>[], (a, b) => a..addAll(b));
            final dir = await getTemporaryDirectory();
            final file = File('${dir.path}/sokolink-share-${DateTime.now().microsecondsSinceEpoch}.jpg');
            await file.writeAsBytes(bytes, flush: true);
            files.add(XFile(file.path));
          }
        } finally { client.close(force: true); }
      }
    } catch (e) {
      debugPrint('SokoLink share image unavailable: $e');
    }
    await SharePlus.instance.share(ShareParams(
      title: 'SokoLink • ${p.name}',
      text: text,
      files: files.isEmpty ? null : files,
    ));
  }

  Widget _shop() => CustomScrollView(slivers:[
    SliverToBoxAdapter(child:_header()),
    SliverToBoxAdapter(child:MarketplacePromoBanner(language:appLanguage,onTap:(index)=>_handlePromoAction(index))),
    SliverToBoxAdapter(child:Padding(padding:const EdgeInsets.fromLTRB(20,4,20,16),child:Row(children:[
      Expanded(child:TextField(onChanged:(v)=>setState(()=>search=v),
        decoration:InputDecoration(hintText:tr('Search products...'),prefixIcon:const Icon(Icons.search,color:green),filled:true,fillColor:Colors.white,border:OutlineInputBorder(borderRadius:BorderRadius.circular(16),borderSide:BorderSide.none)))),
      const SizedBox(width:6),
      IconButton(tooltip:'Save this search and get alerts',onPressed:_saveCurrentSearch,icon:const Icon(Icons.notifications_active_outlined,color:green)),
    ]))),
    SliverToBoxAdapter(child:AnimatedWelcomeMarketplaceHero(onTap:()=>_handlePromoAction(0))),
    SliverToBoxAdapter(child:SizedBox(height:76,child:ListView.separated(padding:const EdgeInsets.fromLTRB(20,18,20,4),scrollDirection:Axis.horizontal,itemCount:cats.length,
      separatorBuilder:(_,__)=>const SizedBox(width:9),itemBuilder:(c,i)=>ChoiceChip(label:Text(cats[i]),selected:category==i,onSelected:(_)=>setState(()=>category=i),
      selectedColor:green,backgroundColor:Colors.white,labelStyle:TextStyle(color:category==i?Colors.white:ink,fontWeight:FontWeight.w600),side:BorderSide.none)))),
    SliverToBoxAdapter(child:Padding(padding:const EdgeInsets.fromLTRB(20,18,20,12),child:Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[
      const Text('Popular near you',style:TextStyle(fontSize:20,fontWeight:FontWeight.w800,color:ink)),Text('${shown.length} items',style:const TextStyle(color:Colors.black54))]))),
    SliverPadding(padding:const EdgeInsets.fromLTRB(16,0,16,8),sliver:SliverGrid(delegate:SliverChildBuilderDelegate((c,i)=>_card(shown[i]),childCount:shown.length),
      gridDelegate:const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount:2,mainAxisSpacing:12,crossAxisSpacing:12,childAspectRatio:.73))),
    if (supabaseReady && hasMoreProducts)
      SliverToBoxAdapter(child:Padding(padding:const EdgeInsets.fromLTRB(20,8,20,28),child:Center(child:OutlinedButton.icon(
        onPressed:loadingMoreProducts?null:()=>_loadOnlineProducts(loadMore:true),
        icon:loadingMoreProducts?const SizedBox(width:16,height:16,child:CircularProgressIndicator(strokeWidth:2)):const Icon(Icons.expand_more),
        label:Text(loadingMoreProducts?'Loading...':'Load more products')))))
  ]);

  Widget _productVisual(Product p) {
    final local=p.imagePaths.isNotEmpty?p.imagePaths:(p.imagePath==null?<String>[]:[p.imagePath!]);
    final remote=p.imageUrls.isNotEmpty?p.imageUrls:(p.imageUrl==null?<String>[]:[p.imageUrl!]);
    if(local.isNotEmpty && File(local.first).existsSync()) return ClipRRect(borderRadius:BorderRadius.circular(14),child:Image.file(File(local.first),width:double.infinity,height:double.infinity,fit:BoxFit.cover));
    if(remote.isNotEmpty) return ClipRRect(borderRadius:BorderRadius.circular(14),child:Image.network(remote.first,width:double.infinity,height:double.infinity,fit:BoxFit.cover,errorBuilder:(_,__,___)=>const Center(child:Icon(Icons.broken_image_outlined,size:44))));
    return const Center(child:Icon(Icons.image_not_supported_outlined,size:48,color:Colors.black38));
  }

  Widget _card(Product p) => InkWell(onTap:()=>_details(p),borderRadius:BorderRadius.circular(18),child:Container(
    decoration:BoxDecoration(color:Colors.white,borderRadius:BorderRadius.circular(18),boxShadow:[BoxShadow(color:Colors.black.withOpacity(.035),blurRadius:12,offset:const Offset(0,4))]),
    child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Expanded(child:Stack(children:[
        Container(width:double.infinity,decoration:const BoxDecoration(color:Color(0xFFF0F5FC),borderRadius:BorderRadius.vertical(top:Radius.circular(18))),
          child:_productVisual(p)),
        Positioned(left:8,bottom:8,child:Container(
          padding:const EdgeInsets.symmetric(horizontal:9,vertical:5),
          decoration:BoxDecoration(color:Colors.black.withOpacity(.72),borderRadius:BorderRadius.circular(20)),
          child:Text('${p.imagePaths.length+p.imageUrls.length==0?1:p.imagePaths.length+p.imageUrls.length} ${p.imagePaths.length+p.imageUrls.length==1?'photo':'photos'}',
            style:const TextStyle(color:Colors.white,fontSize:10,fontWeight:FontWeight.w700)))),
        if(p.videoUrl!=null && p.videoUrl!.isNotEmpty)
          Positioned(left:8,top:8,child:Container(padding:const EdgeInsets.symmetric(horizontal:8,vertical:5),
            decoration:BoxDecoration(color:green,borderRadius:BorderRadius.circular(20)),
            child:const Row(mainAxisSize:MainAxisSize.min,children:[Icon(Icons.videocam,size:13,color:Colors.white),SizedBox(width:3),Text('Video',style:TextStyle(color:Colors.white,fontSize:10,fontWeight:FontWeight.w700))]))),
        Positioned(right:5,top:5,child:IconButton(onPressed:()=>setState(()=>saved.contains(p.id)?saved.remove(p.id):saved.add(p.id)),
          icon:Icon(saved.contains(p.id)?Icons.favorite:Icons.favorite_border,color:saved.contains(p.id)?Colors.red:ink)))
      ])),
      Padding(padding:const EdgeInsets.fromLTRB(11,10,11,11),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Text(p.name,maxLines:1,overflow:TextOverflow.ellipsis,style:const TextStyle(fontWeight:FontWeight.w700,fontSize:13,color:ink)),
        Row(children:[const Icon(Icons.location_on_outlined,size:12,color:Colors.black45),Text(p.location,style:const TextStyle(fontSize:10,color:Colors.black54))]),
        const SizedBox(height:8),Row(children:[Expanded(child:Text('$currencyCode ${money(priceOf(p))}',style:const TextStyle(fontWeight:FontWeight.w900,color:green,fontSize:13))),
          InkWell(onTap:()=>add(p),borderRadius:BorderRadius.circular(10),child:Container(padding:const EdgeInsets.all(7),decoration:BoxDecoration(color:green,borderRadius:BorderRadius.circular(10)),child:const Icon(Icons.add,color:Colors.white,size:17)))])
      ]))
    ])));

  Widget _sellerInboxEntry(Product p) => FutureBuilder<Map<String, dynamic>?>(
    future: () async {
      if (!supabaseReady || p.id.isEmpty || p.id.startsWith('user-')) return null;
      return Supabase.instance.client.from('products').select('seller_id').eq('id', p.id).maybeSingle();
    }(),
    builder: (context, snapshot) {
      final currentUser = Supabase.instance.client.auth.currentUser;
      if (!supabaseReady || currentUser == null || snapshot.data?['seller_id'] != currentUser.id) {
        return const SizedBox.shrink();
      }
      return SizedBox(
        width: double.infinity,
        child: OutlinedButton.icon(
          icon: const Icon(Icons.inbox_outlined),
          label: const Text('Open seller message inbox'),
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => const SellerInboxPage()),
          ),
        ),
      );
    },
  );

  Widget _sellerRatingSection(Product p) => FutureBuilder<Map<String,dynamic>?>(
    future: () async {
      if (!supabaseReady || p.id.isEmpty || p.id.startsWith('user-')) return null;
      final product = await Supabase.instance.client.from('products').select('seller_id').eq('id',p.id).maybeSingle();
      if (product == null) return null;
      final sellerId = product['seller_id'];
      final profile = await Supabase.instance.client.from('seller_public_profiles').select('full_name').eq('id',sellerId).maybeSingle();
      final rating = await Supabase.instance.client.from('seller_rating_summary').select('average_stars,rating_count').eq('seller_id',sellerId).maybeSingle();
      final badge = await Supabase.instance.client.from('seller_verified_badges').select('seller_id').eq('seller_id',sellerId).maybeSingle();
      return <String,dynamic>{
        'seller_name': profile?['full_name'] ?? 'SokoLink seller',
        'average_stars': rating?['average_stars'],
        'rating_count': rating?['rating_count'] ?? 0,
        'is_verified': badge != null,
        'seller_id': sellerId,
      };
    }(),
    builder:(context,snapshot) {
      if (!supabaseReady || p.id.isEmpty || p.id.startsWith('user-')) return const SizedBox.shrink();
      if (snapshot.connectionState != ConnectionState.done) return const Padding(
        padding: EdgeInsets.symmetric(vertical: 8),
        child: LinearProgressIndicator(),
      );
      if (snapshot.hasError) return const Text('Seller rating is temporarily unavailable.');
      final rating=snapshot.data;
      final average=(rating?['average_stars'] as num?)?.toDouble() ?? 0;
      final count=(rating?['rating_count'] as num?)?.toInt() ?? 0;
      return Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Row(children:[
          const Icon(Icons.storefront_outlined,color:green),
          const SizedBox(width:8),
          Expanded(child:Text('Seller: ${rating?['seller_name'] ?? 'SokoLink seller'}',
            style:const TextStyle(fontWeight:FontWeight.w700))),
        ]),
        Row(children:[
          const Icon(Icons.verified_user_outlined,color:green),
          const SizedBox(width:8),
          Text(count==0?'Not rated yet':'${average.toStringAsFixed(1)} / 5  •  $count buyer ratings',
            style:const TextStyle(fontWeight:FontWeight.w700)),
        ]),
        if (rating?['is_verified'] == true)
          const Padding(padding:EdgeInsets.only(top:6),child:Chip(
            avatar:Icon(Icons.verified,color:Colors.white,size:16),
            label:Text('VERIFIED SELLER',style:TextStyle(color:Colors.white,fontWeight:FontWeight.w900,fontSize:10)),
            backgroundColor:Color(0xFF1769E0),
          )),
        if (supabaseReady && Supabase.instance.client.auth.currentUser != null)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => MarketplaceReportDialog.show(context, targetType: 'account', reportedUserId: rating?['seller_id']?.toString()),
              icon: const Icon(Icons.flag_outlined, color: Colors.deepOrange),
              label: const Text('Report seller account'),
            ),
          ),
        if(count>0) Row(children:List.generate(5,(i)=>Icon(i<average.round()?Icons.star:Icons.star_border,color:Colors.amber,size:19))),
        if(supabaseReady && Supabase.instance.client.auth.currentUser!=null)
          Align(alignment:Alignment.centerLeft,child:TextButton.icon(
            onPressed:()=>Navigator.of(context).push(MaterialPageRoute<void>(builder:(_)=>SellerRatingPage(productId:p.id,productName:p.name,languageCode:appLanguage))),
            icon:const Icon(Icons.star_rate_outlined),label:Text(tr('Rate this seller after purchase')))),
      ]);
    });

  Product _productFromRelatedRow(Map<String,dynamic> row) => Product(
    row['id'].toString(), (row['name']??'').toString(), (row['category']??'Other').toString(),
    (row['emoji']??'🛍️').toString(), (row['price_tzs']??0).toString(),
    (row['location']??'').toString(), (row['description']??'').toString(),
    imageUrl:row['image_url'] as String?,
    imageUrls:List<String>.from(row['image_urls']??(row['image_url']==null?[]:[row['image_url']])),
    videoUrl:row['video_url'] as String?, condition:row['condition'] as String?,
  );

  Widget _relatedProductStrip(String title,List<Product> items) {
    if(items.isEmpty)return const SizedBox.shrink();
    return Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Padding(padding:const EdgeInsets.only(top:18,bottom:9),child:Text(title,style:const TextStyle(fontSize:17,fontWeight:FontWeight.w900,color:ink))),
      SizedBox(height:174,child:ListView.separated(scrollDirection:Axis.horizontal,itemCount:items.length,
        separatorBuilder:(_,__)=>const SizedBox(width:10),itemBuilder:(context,index){
          final item=items[index];
          final url=item.imageUrls.isNotEmpty?item.imageUrls.first:item.imageUrl;
          return SizedBox(width:132,child:InkWell(borderRadius:BorderRadius.circular(14),onTap:(){
            Navigator.pop(context);
            Future<void>.delayed(const Duration(milliseconds:180),()=>_details(item));
          },child:Container(decoration:BoxDecoration(color:Colors.white,borderRadius:BorderRadius.circular(14),border:Border.all(color:const Color(0xFFE4EDF4)),boxShadow:[BoxShadow(color:ink.withOpacity(.06),blurRadius:9)]),
            child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
              Expanded(child:Stack(fit:StackFit.expand,children:[
                ClipRRect(borderRadius:const BorderRadius.vertical(top:Radius.circular(14)),child:url==null||url.isEmpty
                  ?const ColoredBox(color:Color(0xFFEAF3F7),child:Center(child:Text('Photo pending',style:TextStyle(fontSize:10,color:Colors.black45))))
                  :Image.network(url,fit:BoxFit.cover,errorBuilder:(_,__,___)=>const ColoredBox(color:Color(0xFFEAF3F7),child:Center(child:Text('Photo unavailable',style:TextStyle(fontSize:9,color:Colors.black45)))))),
                if(item.videoUrl!=null&&item.videoUrl!.isNotEmpty)const Positioned(right:6,top:6,child:CircleAvatar(radius:13,backgroundColor:Colors.black54,child:Icon(Icons.play_arrow,color:Colors.white,size:18))),
              ])),
              Padding(padding:const EdgeInsets.fromLTRB(8,7,8,7),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
                Text(item.name,maxLines:1,overflow:TextOverflow.ellipsis,style:const TextStyle(fontSize:11,fontWeight:FontWeight.w800,color:ink)),
                Text('TZS ${money(priceOf(item))}',maxLines:1,style:const TextStyle(fontSize:10,fontWeight:FontWeight.w900,color:green)),
              ]))
            ]))));
        })),
    ]);
  }

  Widget _relatedProductsSection(Product product) => FutureBuilder<Map<String,dynamic>>(
    future:() async {
      if(!supabaseReady||product.id.isEmpty||product.id.startsWith('user-'))return <String,dynamic>{};
      final client=Supabase.instance.client;
      final current=await client.from('products').select('seller_id').eq('id',product.id).maybeSingle();
      final similarRows=await client.from('products')
        .select('id,name,category,emoji,price_tzs,location,description,image_url,image_urls,video_url,condition')
        .eq('category',product.category).neq('id',product.id).limit(12);
      List<dynamic> sellerRows=[];
      final sellerId=current?['seller_id'];
      if(sellerId!=null) {
        sellerRows=await client.from('products')
          .select('id,name,category,emoji,price_tzs,location,description,image_url,image_urls,video_url,condition')
          .eq('seller_id',sellerId).neq('id',product.id).limit(8);
      }
      return <String,dynamic>{'similar':similarRows,'seller':sellerRows};
    }(),
    builder:(context,snapshot){
      if(!supabaseReady||product.id.startsWith('user-'))return const SizedBox.shrink();
      if(snapshot.connectionState==ConnectionState.waiting)return const Padding(padding:EdgeInsets.symmetric(vertical:18),child:Center(child:SizedBox(width:20,height:20,child:CircularProgressIndicator(strokeWidth:2))));
      if(snapshot.hasError||!snapshot.hasData)return const SizedBox.shrink();
      final data=snapshot.data!;
      final similar=(data['similar'] as List? ?? const []).map((row)=>_productFromRelatedRow(Map<String,dynamic>.from(row as Map))).toList();
      final seller=(data['seller'] as List? ?? const []).map((row)=>_productFromRelatedRow(Map<String,dynamic>.from(row as Map))).toList();
      final videos=similar.where((item)=>item.videoUrl!=null&&item.videoUrl!.isNotEmpty).toList();
      return Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        _relatedProductStrip('More from this seller',seller),
        _relatedProductStrip('Similar products',similar),
        _relatedProductStrip('Related product videos',videos),
        if(seller.isEmpty&&similar.isEmpty)const Padding(padding:EdgeInsets.only(top:12),child:Text('More matching listings will appear as sellers add products.',style:TextStyle(fontSize:12,color:Colors.black54))),
      ]);
    },
  );

  void _details(Product p) {
    if (supabaseReady && Supabase.instance.client.auth.currentUser != null && p.id.isNotEmpty && !p.id.startsWith('user-')) {
      Supabase.instance.client.rpc('record_product_view', params: {'p_product_id': p.id}).catchError((e) {
        debugPrint('SokoLink product view tracking unavailable: $e');
        return false;
      });
    }
    final local=p.imagePaths.isNotEmpty?p.imagePaths:(p.imagePath==null?<String>[]:[p.imagePath!]);
    final remote=p.imageUrls.isNotEmpty?p.imageUrls:(p.imageUrl==null?<String>[]:[p.imageUrl!]);
    final photoCount=local.length+remote.length;
    var currentPhotoIndex=0;
    showModalBottomSheet(context:context,isScrollControlled:true,shape:const RoundedRectangleBorder(borderRadius:BorderRadius.vertical(top:Radius.circular(24))),
      builder:(ctx)=>StatefulBuilder(builder:(ctx,setSheet)=>Padding(padding:const EdgeInsets.all(20),child:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.start,children:[
      if(photoCount>0)
        SizedBox(height:230,child:Stack(children:[
          PageView(
            onPageChanged:(index)=>setSheet(()=>currentPhotoIndex=index),
            children:[
              ...local.map((path)=>ClipRRect(borderRadius:BorderRadius.circular(14),child:Image.file(File(path),fit:BoxFit.cover,width:double.infinity))),
              ...remote.map((url)=>ClipRRect(borderRadius:BorderRadius.circular(14),child:Image.network(url,fit:BoxFit.cover,width:double.infinity,errorBuilder:(_,__,___)=>const Center(child:Icon(Icons.broken_image_outlined,size:45))))),
            ],
          ),
          Positioned(left:10,bottom:10,child:Container(padding:const EdgeInsets.symmetric(horizontal:10,vertical:6),
            decoration:BoxDecoration(color:Colors.black.withOpacity(.72),borderRadius:BorderRadius.circular(20)),
            child:Text('${tr('Photo')} ${(currentPhotoIndex+1).clamp(1,photoCount)} of $photoCount',style:const TextStyle(color:Colors.white,fontWeight:FontWeight.w700,fontSize:12)))),
        ])),
      if(p.videoUrl!=null && p.videoUrl!.isNotEmpty)
        Padding(padding:const EdgeInsets.only(top:8),child:Align(alignment:Alignment.centerLeft,child:Chip(avatar:const Icon(Icons.videocam,color:Colors.white,size:16),label:const Text('Video available',style:TextStyle(color:Colors.white)),backgroundColor:green))),
      
      const SizedBox(height:14),
      Text(p.name,style:const TextStyle(fontSize:22,fontWeight:FontWeight.w800,color:ink)),
      Text('TZS ${money(priceOf(p))} • ${p.location}',style:const TextStyle(color:green,fontWeight:FontWeight.bold)),
      const SizedBox(height:8),
      Text('${tr('Category:')} ${p.category}'),
      Text('${tr('Condition:')} ${p.condition == null ? tr('Not specified') : p.condition}'),
      const SizedBox(height:12),
      Text(p.description.isEmpty ? 'No additional description provided by the seller.' : p.description),
      if(p.videoUrl!=null && p.videoUrl!.isNotEmpty) Padding(padding:const EdgeInsets.only(top:16),child:ProductVideoPlayer(url:p.videoUrl!)),
      const SizedBox(height:14),
      _sellerRatingSection(p),
      _relatedProductsSection(p),
      const SizedBox(height:16),
      Container(width:double.infinity,padding:const EdgeInsets.all(12),decoration:BoxDecoration(color:const Color(0xFFFFF7E6),borderRadius:BorderRadius.circular(12)),child:Text('${tr('SAFETY NOTICE')}: Keep all communication and arrangements inside SokoLink. Do not share phone numbers, email addresses or external links, and do not pay or complete a deal outside the app. This helps protect both buyer and seller.',style:TextStyle(fontSize:12,fontWeight:FontWeight.w600))),
      const SizedBox(height:12),
      if(p.id.isNotEmpty && !p.id.startsWith('user-'))
        SizedBox(width:double.infinity,child:OutlinedButton.icon(
          onPressed:()=>_shareProduct(p),
          icon:const Icon(Icons.share_outlined),
          label:const Text('Share product • WhatsApp and more'),
        )),
      if(supabaseReady && Supabase.instance.client.auth.currentUser != null && p.id.isNotEmpty && !p.id.startsWith('user-'))
        SizedBox(width:double.infinity,child:TextButton.icon(
          onPressed:()=>MarketplaceReportDialog.show(context,targetType:'listing',productId:p.id),
          icon:const Icon(Icons.flag_outlined,color:Colors.deepOrange),
          label:const Text('Report this listing'),
        )),
      if(supabaseReady && Supabase.instance.client.auth.currentUser != null && p.id.isNotEmpty && !p.id.startsWith('user-'))
        SizedBox(width:double.infinity,child:OutlinedButton.icon(
          icon:const Icon(Icons.chat_bubble_outline),
          label:Text(tr('Chat with seller')),
          onPressed:(){
            Navigator.pop(ctx);
            Navigator.of(context).push(MaterialPageRoute<void>(builder:(_)=>ProductChatPage(productId:p.id,productName:p.name)));
          },
        )),
      _sellerInboxEntry(p),
      const SizedBox(height:8),
      SizedBox(width:double.infinity,child:FilledButton(onPressed:(){add(p);Navigator.pop(ctx);ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(tr('Added to cart'))));},child:Text(tr('Add to cart'))))
    ])))));

  }

  Widget _saved() => _simpleList('Saved products',myProducts.where((p)=>saved.contains(p.id)).toList(),'No saved products yet');
  Widget _simpleList(String title,List<Product> list,String empty) => Column(children:[
    _header(),Padding(padding:const EdgeInsets.all(20),child:Align(alignment:Alignment.centerLeft,child:Text(title,style:const TextStyle(fontSize:22,fontWeight:FontWeight.w800,color:ink)))),
    if(list.isEmpty) Expanded(child:Center(child:Text(empty,style:const TextStyle(color:Colors.black54))))
    else Expanded(child:ListView(children:list.map((p)=>ListTile(leading:Text(p.emoji,style:const TextStyle(fontSize:30)),title:Text(p.name),subtitle:Text('${formatTzs(priceOf(p))} • ${p.location}'),trailing:IconButton(icon:const Icon(Icons.add_shopping_cart,color:green),onPressed:()=>add(p)))).toList()))
  ]);

  Widget _cart() => Column(children:[
    _header(),const Padding(padding:EdgeInsets.all(20),child:Align(alignment:Alignment.centerLeft,child:Text('Your cart',style:TextStyle(fontSize:22,fontWeight:FontWeight.w800,color:ink)))),
    if(cart.isEmpty) Expanded(child:Center(child:Text(tr('Your cart is empty')))),
    if(cart.isNotEmpty) Expanded(child:ListView(children:myProducts.where((p)=>cart.containsKey(p.id)).map((p)=>ListTile(
      leading:Text(p.emoji,style:const TextStyle(fontSize:30)),
      title:Text(p.name),
      subtitle:Text('${formatTzs(priceOf(p))} each • Tap to view item and seller details'),
      onTap:()=>_details(p),
      trailing:Row(mainAxisSize:MainAxisSize.min,children:[
        IconButton(tooltip:'View item details',onPressed:()=>_details(p),icon:const Icon(Icons.info_outline,color:green)),
        IconButton(tooltip:'Decrease quantity',onPressed:()=>changeQty(p,-1),icon:const Icon(Icons.remove_circle_outline)),
        Text('${cart[p.id]}'),
        IconButton(tooltip:'Increase quantity',onPressed:()=>changeQty(p,1),icon:const Icon(Icons.add_circle_outline,color:green))
      ]))).toList())),
    if(cart.isNotEmpty) Padding(padding:const EdgeInsets.all(20),child:Column(children:[
      Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[const Text('Subtotal',style:TextStyle(fontSize:16)),Text('TZS ${money(total)}',style:const TextStyle(fontSize:18,fontWeight:FontWeight.w900,color:green))]),
      const SizedBox(height:12),SizedBox(width:double.infinity,child:FilledButton(onPressed:_checkout,child:Text(tr('Continue to checkout'))))
    ]))
  ]);

  void _checkout() {
    if (countryCode=='KE') {
      showDialog(context:context,builder:(ctx)=>AlertDialog(
        title:const Text('Kenya checkout is coming soon'),
        content:const Text('Kenya listings and KES prices are being prepared. Orders, delivery and payment in Kenya will be enabled after the Kenya payment and delivery setup is completed.'),
        actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('OK'))],
      ));
      return;
    }
    final name=TextEditingController(), phone=TextEditingController(), address=TextEditingController(), paymentReference=TextEditingController();
    final form=GlobalKey<FormState>();
    final orderImages=<XFile>[];
    var fulfillmentMethod='delivery';
    var paymentMethod='cash_on_delivery';
    var selectedRegion='Dar es Salaam';
    var selectedDistrict=regionDistricts[selectedRegion]!.first;
    var selectedWard=regionDistrictWards['$selectedRegion|$selectedDistrict']!.first;
    final picker=ImagePicker();
    var submittingOrder=false;
    var submitStatus='Submitting your order...';
    showModalBottomSheet(context:context,isScrollControlled:true,useSafeArea:true,backgroundColor:Colors.white,shape:const RoundedRectangleBorder(borderRadius:BorderRadius.vertical(top:Radius.circular(24))),
      builder:(ctx)=>StatefulBuilder(builder:(ctx,setModalState)=>AnimatedPadding(duration:const Duration(milliseconds:180),curve:Curves.easeOut,padding:EdgeInsets.fromLTRB(20,24,20,MediaQuery.of(ctx).viewInsets.bottom+24),child:Form(key:form,child:SingleChildScrollView(key:const PageStorageKey('sokolink-checkout-scroll'),keyboardDismissBehavior:ScrollViewKeyboardDismissBehavior.onDrag,child:Column(crossAxisAlignment:CrossAxisAlignment.start,mainAxisSize:MainAxisSize.min,children:[
        const Text('Checkout',style:TextStyle(fontSize:24,fontWeight:FontWeight.w900,color:ink)),
        const SizedBox(height:8),Text('Total: $currencyCode ${money(total)}',style:const TextStyle(color:green,fontWeight:FontWeight.bold)),
        const SizedBox(height:16),TextFormField(controller:name,decoration:InputDecoration(labelText:tr('Full name'),border:OutlineInputBorder()),validator:(v)=>v==null||v.trim().isEmpty?tr('Enter your name'):null),
        const SizedBox(height:12),TextFormField(controller:phone,keyboardType:TextInputType.phone,decoration:InputDecoration(labelText:tr('Phone number'),hintText:countryCode=='KE'?'+254...':'+255...',border:const OutlineInputBorder()),validator:(v)=>v==null||v.trim().length<8?tr('Enter a valid phone number'):null),
        const SizedBox(height:16),
        const Text('Delivery option',style:TextStyle(fontSize:16,fontWeight:FontWeight.w800,color:ink)),
        RadioListTile<String>(contentPadding:EdgeInsets.zero,value:'delivery',groupValue:fulfillmentMethod,title:Text(tr('Delivery to my address')),subtitle:Text(tr('Choose your region and district')),onChanged:(v)=>setModalState(()=>fulfillmentMethod=v!)),
        RadioListTile<String>(contentPadding:EdgeInsets.zero,value:'pickup',groupValue:fulfillmentMethod,title:Text(tr('Pickup from seller')),subtitle:Text(tr('I will collect the item myself')),onChanged:(v)=>setModalState(()=>fulfillmentMethod=v!)),
        if(fulfillmentMethod=='delivery') ...[
          const SizedBox(height:8),
          DropdownButtonFormField<String>(value:selectedRegion,isExpanded:true,decoration:InputDecoration(labelText:'Region (Mkoa)'),items:regions.map((v)=>DropdownMenuItem(value:v,child:Text(v))).toList(),onChanged:(v){setModalState(() { selectedRegion=v??regions.first; selectedDistrict=regionDistricts[selectedRegion]!.first; selectedWard=regionDistrictWards['$selectedRegion|$selectedDistrict']!.first; });}),
          const SizedBox(height:12),
          DropdownButtonFormField<String>(value:selectedDistrict,isExpanded:true,decoration:InputDecoration(labelText:'District / Area (Wilaya)'),items:(regionDistricts[selectedRegion]??[]).map((v)=>DropdownMenuItem(value:v,child:Text(v))).toList(),onChanged:(v){setModalState(() { selectedDistrict=v??selectedDistrict; final wards=regionDistrictWards['$selectedRegion|$selectedDistrict']??[]; selectedWard=wards.isNotEmpty?wards.first:''; });}),
          const SizedBox(height:12),
          DropdownButtonFormField<String>(value:selectedWard.isEmpty?null:selectedWard,isExpanded:true,decoration:InputDecoration(labelText:'Ward / Local area (Kata)'),items:(regionDistrictWards['$selectedRegion|$selectedDistrict']??[]).map((v)=>DropdownMenuItem(value:v,child:Text(v))).toList(),onChanged:(v)=>setModalState(()=>selectedWard=v??'')),
          const SizedBox(height:12),
          TextFormField(controller:address,maxLines:2,decoration:InputDecoration(labelText:tr('Street, neighbourhood or landmark (optional)'),hintText:tr('House number, street or nearby landmark'))),
        ] else
          const Padding(padding:EdgeInsets.symmetric(vertical:12),child:Text('No delivery address is needed for pickup.',style:TextStyle(color:Colors.black54))),
        const SizedBox(height:12),
        OutlinedButton.icon(onPressed:() async { final picked=await picker.pickMultiImage(imageQuality:82,maxWidth:1600); if(picked.isNotEmpty) { final saved=await Future.wait(picked.map(_persistPickedImage)); setModalState(() { orderImages.addAll(saved.map((path)=>XFile(path))); }); } },icon:const Icon(Icons.add_photo_alternate_outlined),label:Text('Attach photos (${orderImages.length})')),
        if(orderImages.isNotEmpty) SizedBox(height:86,child:ListView(scrollDirection:Axis.horizontal,children:orderImages.map((x)=>Padding(padding:const EdgeInsets.only(right:8),child:ClipRRect(borderRadius:BorderRadius.circular(10),child:Image.file(File(x.path),width:86,height:86,fit:BoxFit.cover)))).toList())),
        const SizedBox(height:16),
        const Text('Payment method',style:TextStyle(fontSize:16,fontWeight:FontWeight.w800,color:ink)),
        RadioListTile<String>(contentPadding:EdgeInsets.zero,value:'cash_on_delivery',groupValue:paymentMethod,title:Text(tr('Cash on delivery')),subtitle:Text(tr('Pay when you receive or collect your order.')),onChanged:(v)=>setModalState(()=>paymentMethod=v!)),
        RadioListTile<String>(contentPadding:EdgeInsets.zero,value:'nmb_bank',groupValue:paymentMethod,title:Text(tr('NMB Bank transfer')),subtitle:const Text('Account: 24710060884 • Automan Bey Company Limited'),onChanged:(v)=>setModalState(()=>paymentMethod=v!)),
        RadioListTile<String>(contentPadding:EdgeInsets.zero,value:'vodacom_lipa',groupValue:paymentMethod,title:Text(tr('Vodacom Lipa')),subtitle:const Text('Business number: 352261376 • Automan Bey Company Limited'),onChanged:(v)=>setModalState(()=>paymentMethod=v!)),
        RadioListTile<String>(contentPadding:EdgeInsets.zero,value:'mixx_by_yas',groupValue:paymentMethod,title:Text(tr('Mixx by Yas')),subtitle:const Text('Business number: 178504977 • Automan Bey Company Limited'),onChanged:(v)=>setModalState(()=>paymentMethod=v!)),
        if(paymentMethod!='cash_on_delivery') ...[
          const SizedBox(height:8),
          TextFormField(controller:paymentReference,decoration:InputDecoration(labelText:tr('Payment transaction reference (after payment)'),hintText:'Enter transaction ID / reference',border:OutlineInputBorder()),validator:(v)=>paymentMethod!='cash_on_delivery'&&(v==null||v.trim().isEmpty)?'Enter the payment reference after sending payment':null),
          const Padding(padding:EdgeInsets.only(top:6),child:Text('Your payment will be checked by the company. This app does not confirm mobile-money or bank payments automatically yet.',style:TextStyle(fontSize:12,color:Colors.black54))),
        ],
        const SizedBox(height:12),
        SizedBox(width:double.infinity,child:FilledButton(
          style:FilledButton.styleFrom(backgroundColor:green,foregroundColor:Colors.white,minimumSize:const Size.fromHeight(54),disabledBackgroundColor:green,disabledForegroundColor:Colors.white),
          onPressed:submittingOrder?null:(){
            if(!form.currentState!.validate())return;
            if(fulfillmentMethod=='delivery' && selectedWard.isEmpty){ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(tr('Please choose your ward / local area.'))));return;}
            final destination=fulfillmentMethod=='pickup'?'Pickup from seller':'Tanzania, $selectedRegion, $selectedDistrict, $selectedWard${address.text.trim().isEmpty?'':', ${address.text.trim()}'}';
            _submitOrder(ctx,form,name,phone,address,orderImages,destination,paymentMethod,paymentReference.text.trim(),(busy,status)=>setModalState((){submittingOrder=busy;submitStatus=status;}));
          },
          child:submittingOrder?Row(mainAxisAlignment:MainAxisAlignment.center,children:[const SizedBox(width:19,height:19,child:CircularProgressIndicator(strokeWidth:2.2,color:Colors.white)),const SizedBox(width:12),Flexible(child:Text(submitStatus,maxLines:1,overflow:TextOverflow.ellipsis))]):Text(paymentMethod=='cash_on_delivery'?'Place order • Cash on delivery':'Place order • Pay by ${paymentMethod=='nmb_bank'?'NMB Bank':paymentMethod=='vodacom_lipa'?'Vodacom Lipa':'Mixx by Yas'}'),
        ))
      ]))))));
  }

  Future<void> _submitOrder(BuildContext sheetContext, GlobalKey<FormState> form, TextEditingController name, TextEditingController phone, TextEditingController address, List<XFile> orderImages, String deliveryAddress, String paymentMethod, String paymentReference, void Function(bool,String) setOrderBusy) async {
    if (!form.currentState!.validate()) return;
    setOrderBusy(true,'Submitting your order...');
    if (!supabaseReady) {
      final itemSummary = myProducts.where((p)=>cart.containsKey(p.id)).map((p)=>p.name + ' x' + cart[p.id].toString()).join(', ');
      setState(() { orders.insert(0,LocalOrder('ST-' + DateTime.now().millisecondsSinceEpoch.toString(),name.text.trim(),phone.text.trim(),deliveryAddress,itemSummary,money(total),orderImages.map((x)=>x.path).toList())); cart.clear(); tab=3; });
      setOrderBusy(false,'Order saved');
      if (sheetContext.mounted) Navigator.pop(sheetContext);
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(tr('Order saved on this phone only. Online service is not active yet.'))));
      return;
    }
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(tr('Sign in from Account before placing an online order.'))));
      return;
    }
    final selected = myProducts.where((p)=>cart.containsKey(p.id)).toList();
    final uuidPattern = RegExp(r'^[0-9a-fA-F-]{36}');
    if (selected.isEmpty || selected.any((p)=>p.id.length != 36 || !uuidPattern.hasMatch(p.id))) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(tr('Please choose products published in the online marketplace.'))));
      return;
    }
    try {
      // The database creates the order and its items atomically.
      // A later photo-upload problem must not make the customer retry
      // and accidentally create a duplicate order.
      final orderId = await Supabase.instance.client.rpc('place_marketplace_order',params:{
        'p_customer_name':name.text.trim(),
        'p_customer_phone':phone.text.trim(),
        'p_delivery_address':deliveryAddress,
        'p_payment_method':paymentMethod,
        'p_payment_reference':paymentReference,
        'p_items':selected.map((p)=>{'product_id':p.id,'quantity':cart[p.id]}).toList()
      });
      setOrderBusy(true,'Generating your order reference...');
      // Read the persisted order number directly first. This uses the
      // customer's existing "read own orders" RLS policy and avoids making
      // successful order creation depend on an optional helper RPC.
      String orderNumber = '';
      try {
        final orderRow = await Supabase.instance.client
            .from('orders')
            .select('order_number')
            .eq('id', orderId.toString())
            .maybeSingle();
        orderNumber = orderRow?['order_number']?.toString() ?? '';
      } catch (readError) {
        debugPrint('SokoLink direct order number lookup failed: $readError');
      }
      // Keep compatibility with databases where the helper RPC is available.
      if (orderNumber.isEmpty) {
        try {
          final orderNumberResult = await Supabase.instance.client.rpc(
            'get_my_order_number',
            params: {'p_order_id': orderId.toString()},
          );
          orderNumber = orderNumberResult?.toString() ?? '';
        } catch (rpcError) {
          debugPrint('SokoLink order number RPC fallback failed: $rpcError');
        }
      }
      if (orderNumber.isEmpty || orderNumber == 'null') {
        throw Exception('Order was created, but its saved reference number could not be read. Check My Orders before trying again.');
      }

      var photosUploaded = true;
      if(orderImages.isNotEmpty) setOrderBusy(true,'Uploading attached photos...');
      for (final photo in orderImages) {
        try {
          final ext = photo.path.split('.').last.toLowerCase();
          final objectPath = user.id + '/' + orderId.toString() + '/' + DateTime.now().microsecondsSinceEpoch.toString() + '.' + ext;
          await Supabase.instance.client.storage.from('sokotena-order-photos').uploadBinary(objectPath,await File(photo.path).readAsBytes());
        } catch (photoError) {
          photosUploaded = false;
          debugPrint('SokoLink order photo upload failed: $photoError');
        }
      }

      final itemSummary = selected.map((p)=>p.name + ' x' + cart[p.id].toString()).join(', ');
      setOrderBusy(true,'Finishing your order...');
      setState(() { orders.insert(0,LocalOrder(orderNumber,name.text.trim(),phone.text.trim(),deliveryAddress,itemSummary,money(total),orderImages.map((x)=>x.path).toList(),online:true)); cart.clear(); tab=3; });
      await _loadOnlineOrders();
      if (sheetContext.mounted) Navigator.pop(sheetContext);
      if (mounted) {
        await showDialog<void>(
          context: context,
          barrierDismissible: false,
          builder: (dialogContext) => AlertDialog(
            title: Text(tr('Order confirmed')),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(tr('Your order reference code is:')),
                const SizedBox(height: 12),
                SelectableText(orderNumber, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: green)),
                if (!photosUploaded) ...[
                  const SizedBox(height: 12),
                  Text(tr('One or more attached photos could not be uploaded.')),
                ],
              ],
            ),
            actions: [TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('OK'))],
          ),
        );
      }
    } catch (e) {
      setOrderBusy(false,'Could not submit order');
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Order could not be submitted: ' + e.toString())));
    }
  }
  Widget _orders() {
    final orderCards = orders.map((order) {
      final photoWidgets = order.imagePaths
          .where((path) => File(path).existsSync())
          .map((path) => ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Image.file(
                  File(path),
                  width: 72,
                  height: 72,
                  fit: BoxFit.cover,
                ),
              ))
          .toList();

      return Card(
        margin: const EdgeInsets.fromLTRB(16, 4, 16, 10),
        child: InkWell(borderRadius: BorderRadius.circular(20), onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => OrderDetailsPage(order: order.details ?? {'order_number': order.number, 'customer_name': order.customer, 'customer_phone': order.phone, 'delivery_address': order.address, 'total_tzs': order.total, 'status': order.status}, translate: tr))), child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                order.number,
                style: const TextStyle(
                  fontWeight: FontWeight.w900,
                  color: green,
                ),
              ),
              Text(order.items),
              const SizedBox(height: 6),
              Text('${formatTzs(order.total)} • Cash on delivery'),
              Text('Delivery: ${order.address}'),
              Text('Contact: ${order.phone}'),
              if (photoWidgets.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: photoWidgets,
                  ),
                ),
              const SizedBox(height: 8),
              Text(
                order.online ? 'COD order — payment due on delivery.' : 'Local draft — not submitted.',
                style: TextStyle(fontSize: 11, color: Colors.deepOrange),
              ),
              if (order.online && order.id != null &&
                  const ['confirmed','preparing','out_for_delivery','completed'].contains(order.status))
                Align(
                  alignment: Alignment.centerRight,
                  child: OutlinedButton.icon(
                    onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
                      builder: (_) => OrderChatPage(orderId: order.id!, orderNumber: order.number),
                    )),
                    icon: const Icon(Icons.chat_bubble_outline),
                    label: Text(tr('Chat about this order')),
                  ),
                ),
            ],
          ),
        )),
      );
    }).toList();

    return Column(
      children: [
        _header(),
        const Padding(
          padding: EdgeInsets.all(20),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Text(
              'My orders',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: ink,
              ),
            ),
          ),
        ),
        if (orders.isEmpty)
          Expanded(
            child: Center(child: Text(tr('No orders yet'))),
          )
        else
          Expanded(
            child: ListView(children: orderCards),
          ),
      ],
    );
  }

  Future<void> _handlePromoAction(int actionIndex) async {
    if (!mounted) return;
    setState(() => tab = 4);
    var user = supabaseReady ? Supabase.instance.client.auth.currentUser : null;
    if (user == null) {
      await _emailSignIn();
      user = supabaseReady ? Supabase.instance.client.auth.currentUser : null;
      if (user == null || !mounted) return;
    }
    if (actionIndex == 0) return;
    final role = await _currentUserRole();
    if (!mounted) return;
    if (role == 'seller') {
      if (actionIndex == 3) {
        await _addProduct();
      } else {
        await _requestSuperSellerMembership();
      }
    } else if (role == 'customer') {
      await _requestSellerAccess();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Open your account to manage seller access and promotional plans.')),
      );
    }
  }

  Future<void> _requestSuperSellerMembership() async {
    final user = Supabase.instance.client.auth.currentUser;
    if (!supabaseReady || user == null) return;
    try {
      final active = await Supabase.instance.client.from('super_seller_memberships')
        .select('plan_code,ends_at').eq('seller_id', user.id).eq('status', 'active')
        .gt('ends_at', DateTime.now().toUtc().toIso8601String())
        .order('ends_at', ascending: false).limit(1).maybeSingle();
      if (active != null) {
        if (!mounted) return;
        await showDialog<void>(context: context, builder: (ctx) => AlertDialog(
          title: Text(tr('Super Seller is active')),
          content: Text('Your 5% commission waiver and featured placement are active until ${active['ends_at']}.'),
          actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: Text(tr('Close')))],
        ));
        return;
      }
      final pending = await Supabase.instance.client.from('super_seller_memberships')
        .select('id').eq('seller_id', user.id).eq('status', 'pending_review').limit(1).maybeSingle();
      if (pending != null) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Your Super Seller payment is awaiting owner review.')));
        return;
      }
    } catch (e) {
      debugPrint('Super Seller status check failed: $e');
    }
    String plan = 'super_6_months';
    String paymentMethod = 'nmb_bank';
    final reference = TextEditingController();
    final form = GlobalKey<FormState>();
    bool busy = false;
    await showDialog<void>(context: context, builder: (ctx) => StatefulBuilder(
      builder: (ctx, setDialog) => AlertDialog(
        title: Text(tr('Join Super Seller')),
        content: Form(key: form, child: SingleChildScrollView(child: Column(
          mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Your 5% platform commission is waived only after the company verifies and approves your payment.'),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              value: plan, decoration: InputDecoration(labelText: 'Membership plan'),
              items: const [
                DropdownMenuItem(value: 'super_6_months', child: Text('6 months • TZS 250,000')),
                DropdownMenuItem(value: 'super_12_months', child: Text('12 months • TZS 400,000')),
              ],
              onChanged: busy ? null : (v) => setDialog(() => plan = v ?? 'super_6_months'),
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              value: paymentMethod, decoration: InputDecoration(labelText: 'Payment method'),
              items: [
                DropdownMenuItem(value: 'nmb_bank', child: Text('NMB Bank')),
                DropdownMenuItem(value: 'vodacom_lipa', child: Text(tr('Vodacom Lipa'))),
                DropdownMenuItem(value: 'mixx_by_yas', child: Text(tr('Mixx by Yas'))),
              ],
              onChanged: busy ? null : (v) => setDialog(() => paymentMethod = v ?? 'nmb_bank'),
            ),
            const SizedBox(height: 8),
            if (paymentMethod == 'nmb_bank') const Text('NMB Account: 24710060884 • Automan Bey Company Limited', style: TextStyle(fontSize: 12)),
            if (paymentMethod == 'vodacom_lipa') const Text('Vodacom Lipa Business Number: 352261376 • Automan Bey Company Limited', style: TextStyle(fontSize: 12)),
            if (paymentMethod == 'mixx_by_yas') const Text('Mixx by Yas Business Number: 178504977 • Automan Bey Company Limited', style: TextStyle(fontSize: 12)),
            const SizedBox(height: 10),
            TextFormField(controller: reference, decoration: InputDecoration(labelText: 'Payment transaction reference'),
              validator: (v) => v == null || v.trim().length < 3 ? 'Enter the transaction reference after payment' : null),
          ],
        ))),
        actions: [
          TextButton(onPressed: busy ? null : () => Navigator.pop(ctx), child: Text(tr('Cancel'))),
          FilledButton(onPressed: busy ? null : () async {
            if (!form.currentState!.validate()) return;
            setDialog(() => busy = true);
            try {
              await Supabase.instance.client.rpc('request_super_seller_membership', params: {
                'p_plan_code': plan, 'p_payment_method': paymentMethod, 'p_payment_reference': reference.text.trim(),
              });
              if (ctx.mounted) Navigator.pop(ctx);
              if (mounted) ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Payment reference submitted. Membership starts only after owner approval.')),
              );
            } catch (e) {
              setDialog(() => busy = false);
              if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not submit membership request: $e')));
            }
          }, child: Text(busy ? 'Submitting…' : 'Submit payment reference')),
        ],
      ),
    ));
  }

  Future<void> _showSuperSellerReviewPanel() async {
    if (!await _isCurrentUserOwner()) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr('Only the company Owner can approve Super Seller payments.'))));
      return;
    }
    if (!mounted) return;
    Future<List<Map<String, dynamic>>> loadPending() async {
      final rows = await Supabase.instance.client.from('super_seller_memberships')
        .select('id,seller_id,plan_code,amount_tzs,payment_method,payment_reference')
        .eq('status', 'pending_review').order('created_at');
      return List<Map<String, dynamic>>.from(rows);
    }
    var pendingFuture = loadPending();
    await showModalBottomSheet<void>(context: context, isScrollControlled: true, builder: (sheetContext) =>
      StatefulBuilder(builder: (sheetContext, setSheet) => SafeArea(child: SizedBox(
        height: MediaQuery.of(sheetContext).size.height * .82,
        child: Padding(padding: const EdgeInsets.all(16), child: Column(
          crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Super Seller payment reviews', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: ink)),
            const SizedBox(height: 12),
            Expanded(child: FutureBuilder<List<Map<String, dynamic>>>(future: pendingFuture, builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
              if (snapshot.hasError) return Center(child: Text('Could not load requests: ${snapshot.error}'));
              final rows = snapshot.data ?? [];
              if (rows.isEmpty) return const Center(child: Text('No Super Seller payments awaiting review.'));
              return ListView.builder(itemCount: rows.length, itemBuilder: (context, index) {
                final row = rows[index];
                final duration = row['plan_code'] == 'super_12_months' ? '12 months' : '6 months';
                return Card(child: Padding(padding: const EdgeInsets.all(12), child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Seller: ${row['seller_id']}'),
                    Text('$duration • TZS ${money(row['amount_tzs'])}'),
                    Text('Method: ${row['payment_method']}'),
                    SelectableText('Reference: ${row['payment_reference']}'),
                    const SizedBox(height: 8),
                    Row(children: [
                      Expanded(child: OutlinedButton(onPressed: () async {
                        await Supabase.instance.client.rpc('admin_review_super_seller_membership', params: {
                          'p_membership_id': row['id'], 'p_approve': false, 'p_admin_note': 'Payment not verified',
                        });
                        setSheet(() => pendingFuture = loadPending());
                      }, child: const Text('Reject'))),
                      const SizedBox(width: 8),
                      Expanded(child: FilledButton(onPressed: () async {
                        await Supabase.instance.client.rpc('admin_review_super_seller_membership', params: {
                          'p_membership_id': row['id'], 'p_approve': true, 'p_admin_note': null,
                        });
                        setSheet(() => pendingFuture = loadPending());
                      }, child: const Text('Approve & activate'))),
                    ]),
                  ],
                )));
              });
            })),
          ],
        )),
      ))),
    );
  }

  Future<void> _showMyCommissions() async {
    final user = Supabase.instance.client.auth.currentUser;
    if (!supabaseReady || user == null) return;
    try {
      final rows = await Supabase.instance.client
          .from('seller_commissions')
          .select('order_id,gross_item_amount_tzs,commission_rate,commission_amount_tzs,status,created_at')
          .eq('seller_id', user.id)
          .order('created_at', ascending: false);
      int amountFor(String status) => rows
          .where((row) => row['status'] == status)
          .fold<int>(0, (sum, row) =>
              sum + (int.tryParse((row['commission_amount_tzs'] ?? 0).toString()) ?? 0));
      final payable = amountFor('payable');
      final collected = amountFor('collected');
      final reversed = amountFor('reversed');
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(tr('My seller commission')),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(tr('Standard commission: 5% of item value; delivery fees are excluded. Super Seller members are exempt while their approved membership is active. Commission is recorded after order completion; cancelled, returned or refunded orders are reversed.')),
              const SizedBox(height: 16),
              Text('Payable: TZS ${money(payable)}', style: const TextStyle(fontWeight: FontWeight.w800, color: ink)),
              const SizedBox(height: 6),
              Text('Already collected: TZS ${money(collected)}'),
              const SizedBox(height: 6),
              Text('Reversed: TZS ${money(reversed)}'),
              const SizedBox(height: 10),
              Text('Recorded order items: ${rows.length}', style: const TextStyle(color: Colors.black54, fontSize: 12)),
            ],
          ),
          actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: Text(tr('Close')))],
        ),
      );
    } catch (e) {
      debugPrint('SokoLink seller commission summary unavailable: $e');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Commission records are not available yet. Please contact SokoLink support.')),
      );
    }
  }

  Widget _account() => SingleChildScrollView(child: Column(children:[
    _header(),
    Padding(padding:const EdgeInsets.symmetric(horizontal:20,vertical:8),child:SizedBox(width:double.infinity,child:OutlinedButton.icon(onPressed:_testServerConnection,icon:const Icon(Icons.network_check),label:Text(tr('Test server connection'))))),const SizedBox(height:30),const CircleAvatar(radius:38,backgroundColor:Color(0xFFE0EFE4),child:Icon(Icons.person,color:green,size:42)),
    const SizedBox(height:12),Text(tr('Welcome to SokoLink'),style:TextStyle(fontSize:21,fontWeight:FontWeight.w800,color:ink)),
    Padding(padding:const EdgeInsets.all(12),child:Text(!supabaseReady ? 'Online account service is not configured yet.' : Supabase.instance.client.auth.currentUser == null ? 'Sign in with your email address to place orders and manage your account.' : 'Signed in: ${Supabase.instance.client.auth.currentUser!.email ?? ''}',textAlign:TextAlign.center)),
    if (supabaseReady && Supabase.instance.client.auth.currentUser == null)
      Padding(padding:const EdgeInsets.symmetric(horizontal:20),child:SizedBox(width:double.infinity,child:FilledButton.icon(onPressed:_emailSignIn,icon:const Icon(Icons.email_outlined),label:Text(tr('Sign in with email'))))),
    if (supabaseReady && Supabase.instance.client.auth.currentUser != null)
      FutureBuilder<String>(
        future:_currentUserRole(),
        builder:(context,snapshot){
          final role=snapshot.data??'';
          if(role=='customer') return Padding(
            padding:const EdgeInsets.symmetric(horizontal:20,vertical:6),
            child:SizedBox(width:double.infinity,child:FilledButton.icon(
              onPressed:_requestSellerAccess,icon:const Icon(Icons.storefront_outlined),
              label:const Text('Become a seller • Request access'))));
          if(role=='seller') return Column(children:[
            Padding(padding:const EdgeInsets.symmetric(horizontal:20,vertical:6),child:SizedBox(width:double.infinity,child:OutlinedButton.icon(onPressed:_showMyCommissions,icon:const Icon(Icons.percent),label:const Text('My seller commission • 5%')))),
            Padding(padding:const EdgeInsets.symmetric(horizontal:20,vertical:4),child:SizedBox(width:double.infinity,child:FilledButton.icon(onPressed:_requestSuperSellerMembership,icon:const Icon(Icons.workspace_premium),label:const Text('Join Super Seller • from TZS 250,000')))),
          ]);
          if(['admin','owner'].contains(role)) return Padding(padding:const EdgeInsets.symmetric(horizontal:20,vertical:6),child:SizedBox(width:double.infinity,child:OutlinedButton.icon(onPressed:_showMyCommissions,icon:const Icon(Icons.percent),label:Text(tr('Seller commission ledger')))));
          return const SizedBox.shrink();
        },
      ),
    if (supabaseReady && Supabase.instance.client.auth.currentUser != null)
      Padding(
        padding: const EdgeInsets.symmetric(horizontal:20, vertical:4),
        child: OutlinedButton.icon(
          onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const SavedSearchesPage())),
          icon: const Icon(Icons.notifications_active_outlined),
          label: const Text('Manage saved searches'),
        ),
      ),
    if (supabaseReady && Supabase.instance.client.auth.currentUser != null)
      FutureBuilder<String>(
        future: _currentUserRole(),
        builder: (context, snapshot) => snapshot.data == 'seller'
          ? Padding(
              padding: const EdgeInsets.symmetric(horizontal:20, vertical:4),
              child: FilledButton.tonalIcon(
                onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const SellerAnalyticsPage())),
                icon: const Icon(Icons.analytics_outlined),
                label: const Text('Seller performance dashboard'),
              ),
            )
          : const SizedBox.shrink(),
      ),
    if (supabaseReady && Supabase.instance.client.auth.currentUser != null)
      Padding(
        padding: const EdgeInsets.symmetric(horizontal:20),
        child: OutlinedButton.icon(
          onPressed: _isSigningOut ? null : _signOut,
          icon: _isSigningOut
              ? const SizedBox(width:18,height:18,child:CircularProgressIndicator(strokeWidth:2))
              : const Icon(Icons.logout),
          label: Text(_isSigningOut ? 'Signing out…' : tr('Sign out')),
        ),
      ),
    if (supabaseReady && Supabase.instance.client.auth.currentUser != null)
    Padding(padding:const EdgeInsets.fromLTRB(20,18,20,6),child:Align(alignment:Alignment.centerLeft,child:Text(tr('Language'),style:const TextStyle(fontWeight:FontWeight.w800,color:ink)))),
    Padding(padding:const EdgeInsets.symmetric(horizontal:20),child:DropdownButtonFormField<String>(
      value:appLanguage,decoration:InputDecoration(filled:true,fillColor:Colors.white,border:OutlineInputBorder()),
      items:const [DropdownMenuItem(value:'en',child:Text('English')),DropdownMenuItem(value:'sw',child:Text('Kiswahili')),DropdownMenuItem(value:'fr',child:Text('Français')),DropdownMenuItem(value:'ar',child:Text('العربية'))],
      onChanged:(v){if(v!=null)_setLanguage(v);}
    )),
    Padding(padding:const EdgeInsets.fromLTRB(20,18,20,6),child:Align(alignment:Alignment.centerLeft,child:Text(tr('Choose your background'),style:const TextStyle(fontWeight:FontWeight.w800,color:ink)))),
    Padding(padding:const EdgeInsets.symmetric(horizontal:20),child:Wrap(spacing:8,runSpacing:8,children:[
      ChoiceChip(label:Text(tr('Classic Tanzania')),selected:backgroundStyle==0,onSelected:(_)=>_setBackground(0),avatar:const Icon(Icons.flag,color:green)),
      ChoiceChip(label:Text(tr('Green & Blue')),selected:backgroundStyle==1,onSelected:(_)=>_setBackground(1),avatar:const Icon(Icons.palette_outlined,color:flagBlue)),
      ChoiceChip(label:Text(tr('Soft Gradient')),selected:backgroundStyle==2,onSelected:(_)=>_setBackground(2),avatar:const Icon(Icons.gradient,color:gold)),
    ])),
    const ListTile(leading:Icon(Icons.business_outlined,color:green),title:Text('AUTOMAN BEY COMPANY LIMITED')),
    ListTile(leading:const Icon(Icons.location_on_outlined,color:green),title:Text(countryName)),
    const SizedBox(height:12),
    Padding(padding:const EdgeInsets.symmetric(horizontal:20,vertical:6),child:SizedBox(width:double.infinity,child:FilledButton.icon(onPressed:_sendFeedback,icon:const Icon(Icons.campaign_outlined),label:const Text('Complaints & Suggestions / شكاوى واقتراحات')))),
    Padding(padding:const EdgeInsets.symmetric(horizontal:20,vertical:4),child:SizedBox(width:double.infinity,child:OutlinedButton.icon(onPressed:_showFeedbackHistory,icon:const Icon(Icons.history),label:const Text('My reports & suggestions / سجل الشكاوى والاقتراحات')))),
    if (supabaseReady && Supabase.instance.client.auth.currentUser != null)
      FutureBuilder<bool>(
        future: _isCurrentUserSupport(),
        builder: (context, snapshot) => snapshot.data == true
          ? Padding(
              padding: const EdgeInsets.symmetric(horizontal:20, vertical:6),
              child: SizedBox(width:double.infinity,child:FilledButton.icon(
                onPressed:_showAdminFeedbackPanel,
                icon:const Icon(Icons.support_agent),
                label:Text(tr('Support: customer complaints inbox')),
              )),
            )
          : const SizedBox.shrink(),
      ),
    if (supabaseReady && Supabase.instance.client.auth.currentUser != null)
      FutureBuilder<bool>(
        future: _isCurrentUserOwner(),
        builder: (context, snapshot) => snapshot.data == true
          ? Padding(
              padding: const EdgeInsets.symmetric(horizontal:20, vertical:6),
              child: SizedBox(width:double.infinity,child:FilledButton.icon(
                onPressed:_showOwnerTeamPanel,
                icon:const Icon(Icons.manage_accounts_outlined),
                label:const Text('Owner: manage administrators & support'),
              )),
            )
          : const SizedBox.shrink(),
      ),
    if (supabaseReady && Supabase.instance.client.auth.currentUser != null)
      FutureBuilder<bool>(
        future: _isCurrentUserAdmin(),
        builder: (context, snapshot) => snapshot.data == true
          ? Column(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal:20, vertical:6),
                  child: SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: _showAdminFeedbackPanel,
                      icon: const Icon(Icons.admin_panel_settings_outlined),
                      label: Text(tr('Admin: manage customer reports')),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal:20, vertical:6),
                  child: SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: _showAdminSellerApplicationsPanel,
                      icon: const Icon(Icons.verified_user_outlined),
                      label: Text(tr('Admin: approve seller applications')),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal:20, vertical:6),
                  child: SizedBox(
                    width: double.infinity,
                    child: FilledButton.tonalIcon(
                      onPressed: _showAdminOrdersPanel,
                      icon: const Icon(Icons.receipt_long_outlined),
                      label: Text(tr('Admin: manage orders & sales')),
                    ),
                  ),
                ),
              ],
            )
          : const SizedBox.shrink(),
      ),
    if (supabaseReady && Supabase.instance.client.auth.currentUser != null)
      FutureBuilder<bool>(
        future: _isCurrentUserOwner(),
        builder: (context, snapshot) => snapshot.data == true
          ? Padding(
              padding: const EdgeInsets.symmetric(horizontal:20, vertical:6),
              child: SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: _showAdminCommissionPanel,
                  icon: const Icon(Icons.account_balance_wallet_outlined),
                  label: const Text('Owner: approve seller commission collection'),
                ),
              ),
            )
          : const SizedBox.shrink(),
      ),

    if (supabaseReady && Supabase.instance.client.auth.currentUser != null)
      FutureBuilder<String>(
        future:_currentUserRole(),
        builder:(context,snapshot)=>['seller','admin','owner'].contains(snapshot.data)
          ? Column(children:[
              Padding(padding:const EdgeInsets.symmetric(horizontal:20),child:SizedBox(width:double.infinity,child:FilledButton.icon(onPressed:_addProduct,icon:const Icon(Icons.add_box_outlined),label:Text(tr('Add a product'))))),
              Padding(padding:const EdgeInsets.symmetric(horizontal:20,vertical:8),child:SizedBox(width:double.infinity,child:OutlinedButton.icon(onPressed:()=>setState(()=>tab=0),icon:const Icon(Icons.storefront_outlined),label:Text('View my shop (${myProducts.length} products)')))),
              const Padding(padding:EdgeInsets.all(16),child:Text('Online products are shared with customers. Seller access is granted securely by the company.',textAlign:TextAlign.center,style:TextStyle(fontSize:11,color:Colors.black54))),
            ])
          : const SizedBox.shrink(),
      )
  ]));

  Future<String> _currentUserRole() async {
    if (!supabaseReady) return 'customer';
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) return 'customer';
    try {
      final profile = await Supabase.instance.client
          .from('profiles').select('role').eq('id', user.id).maybeSingle();
      return (profile?['role'] ?? 'customer').toString();
    } catch (e) {
      debugPrint('SokoLink role check: $e');
      return 'customer';
    }
  }

  Future<bool> _isCurrentUserAdmin() async {
    final role = await _currentUserRole();
    return role == 'owner' || role == 'admin';
  }

  Future<bool> _isCurrentUserOwner() async => await _currentUserRole() == 'owner';
  Future<bool> _isCurrentUserSupport() async => await _currentUserRole() == 'support';

  Future<void> _showOwnerTeamPanel() async {
    if (!await _isCurrentUserOwner()) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Owner access is required.')),
      );
      return;
    }
    if (!mounted) return;
    final email = TextEditingController();
    String role = 'support';
    await showModalBottomSheet<void>(
      context: context, isScrollControlled: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, setSheet) => SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(16,16,16,MediaQuery.of(sheetContext).viewInsets.bottom+16),
            child: Column(mainAxisSize: MainAxisSize.min,crossAxisAlignment: CrossAxisAlignment.start,children:[
              const Text('Owner • Team access',style:TextStyle(fontSize:20,fontWeight:FontWeight.w800,color:ink)),
              const SizedBox(height:8),
              const Text('Add an existing SokoLink account as an administrator or customer-support agent. The account must already have signed in once.'),
              const SizedBox(height:10),
              const Text('Current team',style:TextStyle(fontWeight:FontWeight.w800)),
              FutureBuilder<List<dynamic>>(
                future: Supabase.instance.client.rpc('owner_list_team_members'),
                builder:(context,snapshot){
                  if(snapshot.hasError) return Text('Team list unavailable: ${snapshot.error}',style:const TextStyle(fontSize:11,color:Colors.red));
                  if(!snapshot.hasData) return const Padding(padding:EdgeInsets.all(8),child:LinearProgressIndicator());
                  final members=snapshot.data!;
                  if(members.isEmpty) return const Text('No staff accounts yet.',style:TextStyle(fontSize:12));
                  return SizedBox(height:112,child:ListView.builder(
                    itemCount:members.length,
                    itemBuilder:(context,index){
                      final member=members[index] as Map;
                      return ListTile(
                        dense:true,contentPadding:EdgeInsets.zero,
                        leading:Icon(member['role']=='owner'?Icons.workspace_premium:member['role']=='admin'?Icons.admin_panel_settings:Icons.support_agent),
                        title:Text((member['user_email']??'').toString(),style:const TextStyle(fontSize:12)),
                        subtitle:Text((member['role']??'').toString().toUpperCase(),style:const TextStyle(fontSize:10)),
                        onTap:()=>setSheet(()=>email.text=(member['user_email']??'').toString()),
                      );
                    },
                  ));
                },
              ),
              const SizedBox(height:12),
              TextField(controller:email,keyboardType:TextInputType.emailAddress,decoration:InputDecoration(labelText:'Team member login email')),
              const SizedBox(height:8),
              DropdownButtonFormField<String>(value:role,decoration:InputDecoration(labelText:'Role'),items:[
                DropdownMenuItem(value:'support',child:Text(tr('Customer support'))),
                DropdownMenuItem(value:'admin',child:Text(tr('Administrator'))),
                DropdownMenuItem(value:'customer',child:Text(tr('Remove staff access'))),
              ],onChanged:(v)=>setSheet(()=>role=v??'support')),
              const SizedBox(height:12),
              SizedBox(width:double.infinity,child:FilledButton.icon(
                onPressed:() async {
                  final address=email.text.trim();
                  if(!address.contains('@')) { ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(tr('Enter a valid account email.')))); return; }
                  try {
                    await Supabase.instance.client.rpc('owner_set_staff_role',params:{'p_user_email':address,'p_role':role});
                    if(sheetContext.mounted) Navigator.pop(sheetContext);
                    if(mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(tr('Team permissions updated.'))));
                  } catch(e) {
                    if(mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Could not update team access: $e')));
                  }
                },
                icon:const Icon(Icons.shield_outlined),label:Text(tr('Save team permissions')),
              )),
              const SizedBox(height:6),
              const Text('Only the Owner can change staff roles. The Owner role cannot be assigned from this screen.',style:TextStyle(fontSize:11,color:Colors.black54)),
            ]),
          ),
        ),
      ),
    );
  }

  Future<void> _showAdminCommissionPanel() async {
    if (!await _isCurrentUserOwner()) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr('Only the company Owner can approve financial collection.'))),
      );
      return;
    }
    if (!mounted) return;

    Future<List<Map<String, dynamic>>> loadCommissions() => Supabase.instance.client
        .from('seller_commissions')
        .select('id,order_id,seller_id,gross_item_amount_tzs,commission_amount_tzs,status,created_at')
        .order('created_at', ascending: false)
        .limit(100);

    var commissionsFuture = loadCommissions();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, setSheet) => SafeArea(
          child: SizedBox(
            height: MediaQuery.of(sheetContext).size.height * .86,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Text('Seller commission reconciliation',
                          style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: ink)),
                      ),
                      IconButton(
                        tooltip: 'Refresh commissions',
                        onPressed: () => setSheet(() => commissionsFuture = loadCommissions()),
                        icon: const Icon(Icons.refresh),
                      ),
                    ],
                  ),
                  const Text(
                    'Record a commission as collected only after the company has actually received it. This does not transfer or collect money automatically.',
                    style: TextStyle(color: Colors.black54, fontSize: 12),
                  ),
                  const SizedBox(height: 12),
                  Expanded(
                    child: FutureBuilder<List<Map<String, dynamic>>>(
                      future: commissionsFuture,
                      builder: (context, snapshot) {
                        if (snapshot.connectionState == ConnectionState.waiting) {
                          return const Center(child: CircularProgressIndicator());
                        }
                        if (snapshot.hasError) {
                          return Center(child: Text('Could not load commissions: ${snapshot.error}'));
                        }
                        final rows = snapshot.data ?? [];
                        if (rows.isEmpty) return const Center(child: Text('No commission entries yet.'));
                        return ListView.separated(
                          itemCount: rows.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 8),
                          itemBuilder: (context, index) {
                            final row = rows[index];
                            final status = (row['status'] ?? 'payable').toString();
                            return Card(
                              child: Padding(
                                padding: const EdgeInsets.all(12),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text('Order: ${row['order_id']}',
                                      style: const TextStyle(fontWeight: FontWeight.w700)),
                                    Text('Seller ID: ${row['seller_id']}',
                                      style: const TextStyle(fontSize: 11, color: Colors.black54)),
                                    Text('Sale value: ${formatTzs(row['gross_item_amount_tzs'])}'),
                                    Text('5% commission: ${formatTzs(row['commission_amount_tzs'])}',
                                      style: const TextStyle(fontWeight: FontWeight.w800, color: ink)),
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      children: [
                                        Chip(label: Text(status)),
                                        if (status == 'payable')
                                          FilledButton.tonal(
                                            onPressed: () async {
                                              final reference = TextEditingController();
                                              final savedReference = await showDialog<String>(
                                                context: sheetContext,
                                                builder: (dialogContext) => AlertDialog(
                                                  title: const Text('Record commission collection'),
                                                  content: TextField(
                                                    controller: reference,
                                                    autofocus: true,
                                                    decoration: InputDecoration(
                                                      labelText: 'Receipt / transfer reference',
                                                      hintText: 'Required',
                                                    ),
                                                  ),
                                                  actions: [
                                                    TextButton(onPressed: () => Navigator.pop(dialogContext), child: Text(tr('Cancel'))),
                                                    FilledButton(
                                                      onPressed: () {
                                                        final value = reference.text.trim();
                                                        if (value.isNotEmpty) Navigator.pop(dialogContext, value);
                                                      },
                                                      child: const Text('Confirm received'),
                                                    ),
                                                  ],
                                                ),
                                              );
                                              reference.dispose();
                                              if (savedReference == null || savedReference.trim().isEmpty) return;
                                              try {
                                                final user = Supabase.instance.client.auth.currentUser;
                                                if (user == null) throw Exception('Sign in again to continue.');
                                                final updatedRows = await Supabase.instance.client
                                                    .from('seller_commissions')
                                                    .update({
                                                      'status': 'collected',
                                                      'settled_at': DateTime.now().toUtc().toIso8601String(),
                                                      'settlement_reference': savedReference.trim(),
                                                      'collected_by': user.id,
                                                    })
                                                    .eq('id', row['id'])
                                                    .eq('status', 'payable')
                                                    .select('id');
                                                if ((updatedRows as List).isEmpty) {
                                                  throw Exception('This commission was already reconciled or is no longer payable.');
                                                }
                                                if (!mounted || !sheetContext.mounted) return;
                                                setSheet(() => commissionsFuture = loadCommissions());
                                                ScaffoldMessenger.of(context).showSnackBar(
                                                  const SnackBar(content: Text('Commission collection recorded.')),
                                                );
                                              } catch (e) {
                                                if (mounted) ScaffoldMessenger.of(context).showSnackBar(
                                                  SnackBar(content: Text('Could not record collection: $e')),
                                                );
                                              }
                                            },
                                            child: const Text('Mark collected'),
                                          ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _showAdminOrdersPanel() async {
    if (!await _isCurrentUserAdmin()) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Admin access is required.')),
      );
      return;
    }
    if (!mounted) return;
    final ownerCanReviewPayments = await _isCurrentUserOwner();

    Future<List<Map<String, dynamic>>> loadOrders() => Supabase.instance.client
        .from('orders')
        .select('id,order_number,customer_name,customer_phone,delivery_address,total_tzs,status,payment_method,payment_status,payment_reference,created_at,order_items(product_name,quantity,line_total_tzs)')
        .order('created_at', ascending: false)
        .limit(100);

    var ordersFuture = loadOrders();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, setSheet) => SafeArea(
          child: SizedBox(
            height: MediaQuery.of(sheetContext).size.height * .88,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Text('Orders & sales management',
                          style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: ink)),
                      ),
                      IconButton(
                        tooltip: 'Refresh orders',
                        onPressed: () => setSheet(() => ordersFuture = loadOrders()),
                        icon: const Icon(Icons.refresh),
                      ),
                    ],
                  ),
                  const Text(
                    'Update delivery and sale status. Commission is recorded when an eligible order is completed.',
                    style: TextStyle(color: Colors.black54, fontSize: 12),
                  ),
                  const SizedBox(height: 12),
                  Expanded(
                    child: FutureBuilder<List<Map<String, dynamic>>>(
                      future: ordersFuture,
                      builder: (context, snapshot) {
                        if (snapshot.connectionState == ConnectionState.waiting) {
                          return const Center(child: CircularProgressIndicator());
                        }
                        if (snapshot.hasError) {
                          return Center(child: Text('Could not load orders: ${snapshot.error}'));
                        }
                        final rows = snapshot.data ?? [];
                        if (rows.isEmpty) return const Center(child: Text('No orders yet.'));
                        return ListView.separated(
                          itemCount: rows.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 8),
                          itemBuilder: (context, index) {
                            final row = rows[index];
                            final status = (row['status'] ?? 'pending').toString();
                            final items = (row['order_items'] as List? ?? [])
                                .map((item) => '${item['product_name'] ?? 'Item'} × ${item['quantity'] ?? 1}')
                                .join(', ');
                            final paymentMethod = (row['payment_method'] ?? 'cash_on_delivery').toString();
                            final paymentStatus = (row['payment_status'] ?? 'unpaid').toString();
                            final reference = (row['payment_reference'] ?? '').toString();
                            return Card(
                              child: Padding(
                                padding: const EdgeInsets.all(12),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Expanded(child: Text(
                                          (row['order_number'] ?? row['id']).toString(),
                                          style: const TextStyle(fontWeight: FontWeight.w800),
                                        )),
                                        Chip(label: Text(status.replaceAll('_', ' '))),
                                      ],
                                    ),
                                    Text('${row['customer_name'] ?? ''} • ${row['customer_phone'] ?? ''}'),
                                    Text((row['delivery_address'] ?? '').toString(),
                                      style: const TextStyle(color: Colors.black54, fontSize: 12)),
                                    const SizedBox(height: 5),
                                    Text('Items: $items'),
                                    Text('Total: ${formatTzs(row['total_tzs'] ?? 0)}',
                                      style: const TextStyle(fontWeight: FontWeight.w800, color: ink)),
                                    Text('Payment: $paymentMethod • $paymentStatus',
                                      style: const TextStyle(fontSize: 12, color: Colors.black54)),
                                    if (reference.isNotEmpty)
                                      Text('Reference: $reference',
                                        style: const TextStyle(fontSize: 12, color: Colors.black54)),
                                    if (paymentStatus == 'pending_review' && ownerCanReviewPayments)
                                      Align(
                                        alignment: Alignment.centerRight,
                                        child: TextButton.icon(
                                          onPressed: () async {
                                            final verified = await showDialog<bool>(
                                              context: sheetContext,
                                              builder: (dialogContext) => AlertDialog(
                                                title: const Text('Review manual payment'),
                                                content: Text('Have you checked the payment in the company account and confirmed this reference?\n\n$reference'),
                                                actions: [
                                                  TextButton(
                                                    onPressed: () => Navigator.pop(dialogContext, false),
                                                    child: const Text('Mark not received'),
                                                  ),
                                                  FilledButton(
                                                    onPressed: () => Navigator.pop(dialogContext, true),
                                                    child: const Text('Confirm received'),
                                                  ),
                                                ],
                                              ),
                                            );
                                            if (verified == null) return;
                                            try {
                                              await Supabase.instance.client.rpc(
                                                'admin_review_order_payment',
                                                params: {'p_order_id': row['id'], 'p_mark_paid': verified},
                                              );
                                              if (!mounted || !sheetContext.mounted) return;
                                              setSheet(() => ordersFuture = loadOrders());
                                              ScaffoldMessenger.of(context).showSnackBar(
                                                SnackBar(content: Text(verified ? 'Payment verified.' : 'Payment marked as not received.')),
                                              );
                                            } catch (e) {
                                              if (mounted) ScaffoldMessenger.of(context).showSnackBar(
                                                SnackBar(content: Text('Could not review payment: $e')),
                                              );
                                            }
                                          },
                                          icon: const Icon(Icons.verified_outlined),
                                          label: const Text('Review payment reference'),
                                        ),
                                      ),
                                    const SizedBox(height: 8),
                                    Align(
                                      alignment: Alignment.centerRight,
                                      child: OutlinedButton.icon(
                                        onPressed: () async {
                                          var nextStatus = status;
                                          final selected = await showDialog<String>(
                                            context: sheetContext,
                                            builder: (dialogContext) => StatefulBuilder(
                                              builder: (dialogContext, setDialog) => AlertDialog(
                                                title: const Text('Update order status'),
                                                content: DropdownButtonFormField<String>(
                                                  value: nextStatus,
                                                  decoration: InputDecoration(labelText: 'New status'),
                                                  items: [
                                                    if (status == 'awaiting_payment')
                                                      const DropdownMenuItem(value: 'awaiting_payment', child: Text('Awaiting payment')),
                                                    const DropdownMenuItem(value: 'pending', child: Text('Pending')),
                                                    const DropdownMenuItem(value: 'confirmed', child: Text('Confirmed')),
                                                    const DropdownMenuItem(value: 'preparing', child: Text('Preparing')),
                                                    const DropdownMenuItem(value: 'out_for_delivery', child: Text('Out for delivery')),
                                                    const DropdownMenuItem(value: 'completed', child: Text('Completed')),
                                                    const DropdownMenuItem(value: 'cancelled', child: Text('Cancelled')),
                                                    const DropdownMenuItem(value: 'returned', child: Text('Returned')),
                                                    const DropdownMenuItem(value: 'refunded', child: Text('Refunded')),
                                                  ],
                                                  onChanged: (value) => setDialog(() => nextStatus = value ?? status),
                                                ),
                                                actions: [
                                                  TextButton(onPressed: () => Navigator.pop(dialogContext), child: Text(tr('Cancel'))),
                                                  FilledButton(onPressed: () => Navigator.pop(dialogContext, nextStatus), child: Text(tr('Save'))),
                                                ],
                                              ),
                                            ),
                                          );
                                          if (selected == null || selected == status) return;
                                          try {
                                            await Supabase.instance.client.rpc(
                                              'admin_update_order_status',
                                              params: {'p_order_id': row['id'], 'p_new_status': selected},
                                            );
                                            if (!mounted || !sheetContext.mounted) return;
                                            setSheet(() => ordersFuture = loadOrders());
                                            ScaffoldMessenger.of(context).showSnackBar(
                                              const SnackBar(content: Text('Order status updated.')),
                                            );
                                          } catch (e) {
                                            if (mounted) ScaffoldMessenger.of(context).showSnackBar(
                                              SnackBar(content: Text('Could not update order: $e')),
                                            );
                                          }
                                        },
                                        icon: const Icon(Icons.edit_outlined),
                                        label: Text(tr('Update status')),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _showAdminFeedbackPanel() async {
    final role = await _currentUserRole();
    if (!['owner','admin','support'].contains(role)) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Support or administrator access is required.')),
      );
      return;
    }
    if (!mounted) return;
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, setSheet) => SafeArea(
          child: SizedBox(
            height: MediaQuery.of(sheetContext).size.height * .88,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Customer complaints & suggestions',
                    style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: ink)),
                  const SizedBox(height: 6),
                  const Text('Review reports, update their status, and send a reply to the customer.',
                    style: TextStyle(color: Colors.black54, fontSize: 12)),
                  const SizedBox(height: 12),
                  Expanded(
                    child: FutureBuilder<List<Map<String, dynamic>>>(
                      future: Supabase.instance.client
                        .from('customer_feedback')
                        .select('id,user_id,type,subject,details,status,admin_reply,created_at')
                        .order('created_at', ascending: false)
                        .limit(100),
                      builder: (context, snapshot) {
                        if (snapshot.connectionState == ConnectionState.waiting) {
                          return const Center(child: CircularProgressIndicator());
                        }
                        if (snapshot.hasError) {
                          return Center(child: Text('Could not load reports: ${snapshot.error}'));
                        }
                        final rows = snapshot.data ?? [];
                        if (rows.isEmpty) return const Center(child: Text('No customer reports yet.'));
                        return ListView.separated(
                          itemCount: rows.length,
                          separatorBuilder: (_, __) => const Divider(height: 20),
                          itemBuilder: (context, index) {
                            final row = rows[index];
                            final status = (row['status'] ?? 'received').toString();
                            final type = (row['type'] ?? 'other').toString().replaceAll('_', ' ');
                            final created = DateTime.tryParse((row['created_at'] ?? '').toString());
                            return Card(
                              child: Padding(
                                padding: const EdgeInsets.all(12),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(children: [
                                      Expanded(child: Text((row['subject'] ?? '').toString(),
                                        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15))),
                                      Chip(label: Text(status.replaceAll('_', ' '))),
                                    ]),
                                    Text('${type.toUpperCase()} • Customer ID: ${row['user_id']}',
                                      style: const TextStyle(fontSize: 10, color: Colors.black54)),
                                    if (created != null)
                                      Text(created.toLocal().toString().substring(0, 16),
                                        style: const TextStyle(fontSize: 11, color: Colors.black54)),
                                    const SizedBox(height: 8),
                                    Text((row['details'] ?? '').toString()),
                                    if ((row['admin_reply'] ?? '').toString().trim().isNotEmpty) ...[
                                      const SizedBox(height: 8),
                                      Text('Previous reply: ${row['admin_reply']}',
                                        style: const TextStyle(color: green, fontWeight: FontWeight.w600)),
                                    ],
                                    const SizedBox(height: 8),
                                    Align(
                                      alignment: Alignment.centerRight,
                                      child: FilledButton.tonalIcon(
                                        onPressed: () async {
                                          final reply = TextEditingController(text: (row['admin_reply'] ?? '').toString());
                                          String nextStatus = status;
                                          final form = GlobalKey<FormState>();
                                          final saved = await showDialog<bool>(
                                            context: sheetContext,
                                            builder: (dialogContext) => StatefulBuilder(
                                              builder: (dialogContext, setDialog) => AlertDialog(
                                                title: const Text('Update customer report'),
                                                content: Form(
                                                  key: form,
                                                  child: Column(
                                                    mainAxisSize: MainAxisSize.min,
                                                    children: [
                                                      DropdownButtonFormField<String>(
                                                        value: nextStatus,
                                                        decoration: InputDecoration(labelText: 'Status'),
                                                        items: const [
                                                          DropdownMenuItem(value: 'received', child: Text('Received')),
                                                          DropdownMenuItem(value: 'under_review', child: Text('Under review')),
                                                          DropdownMenuItem(value: 'in_progress', child: Text('In progress')),
                                                          DropdownMenuItem(value: 'resolved', child: Text('Resolved')),
                                                          DropdownMenuItem(value: 'closed', child: Text('Closed')),
                                                        ],
                                                        onChanged: (value) => setDialog(() => nextStatus = value ?? 'received'),
                                                      ),
                                                      const SizedBox(height: 12),
                                                      TextFormField(
                                                        controller: reply,
                                                        maxLines: 4,
                                                        decoration: InputDecoration(labelText: 'Reply to customer'),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                                actions: [
                                                  TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: Text(tr('Cancel'))),
                                                  FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Save update')),
                                                ],
                                              ),
                                            ),
                                          );
                                          if (saved != true) return;
                                          try {
                                            await Supabase.instance.client
                                              .from('customer_feedback')
                                              .update({
                                                'status': nextStatus,
                                                'admin_reply': reply.text.trim().isEmpty ? null : reply.text.trim(),
                                                'updated_at': DateTime.now().toUtc().toIso8601String(),
                                              })
                                              .eq('id', row['id']);
                                            if (sheetContext.mounted) {
                                              setSheet(() {});
                                              ScaffoldMessenger.of(context).showSnackBar(
                                                const SnackBar(content: Text('Customer report updated.')),
                                              );
                                            }
                                          } catch (e) {
                                            if (mounted) ScaffoldMessenger.of(context).showSnackBar(
                                              SnackBar(content: Text('Update failed. Check that the latest feedback SQL migrations are applied.')),
                                            );
                                          } finally {
                                            reply.dispose();
                                          }
                                        },
                                        icon: const Icon(Icons.edit_outlined),
                                        label: Text(tr('Review / reply')),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _sendFeedback() async {
    final user = supabaseReady ? Supabase.instance.client.auth.currentUser : null;
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please sign in with email before sending a report or suggestion.')));
      return;
    }
    String kind = 'complaint';
    final subject = TextEditingController();
    final details = TextEditingController();
    final form = GlobalKey<FormState>();
    await showDialog(context: context, builder: (dialogContext) => StatefulBuilder(builder: (dialogContext, setDialog) => AlertDialog(
      title: const Text('Complaints & Suggestions'),
      content: Form(key: form, child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
        DropdownButtonFormField<String>(
          value: kind,
          decoration: InputDecoration(labelText: 'Report type'),
          items: const [
            DropdownMenuItem(value: 'complaint', child: Text('Complaint / شكوى')),
            DropdownMenuItem(value: 'suggestion', child: Text('Suggestion / اقتراح')),
            DropdownMenuItem(value: 'service_issue', child: Text('Service issue / قصور في الخدمة')),
            DropdownMenuItem(value: 'other', child: Text('Other / أخرى')),
          ],
          onChanged: (v) => setDialog(() => kind = v ?? 'complaint'),
        ),
        TextFormField(controller: subject, decoration: InputDecoration(labelText: 'Subject / عنوان البلاغ'), validator: (v) => v == null || v.trim().isEmpty ? 'Please enter a subject' : null),
        TextFormField(controller: details, maxLines: 5, decoration: InputDecoration(labelText: 'Details / التفاصيل'), validator: (v) => v == null || v.trim().length < 10 ? 'Please add more details (at least 10 characters)' : null),
      ]))),
      actions: [
        TextButton(onPressed: () => Navigator.pop(dialogContext), child: Text(tr('Cancel'))),
        FilledButton.icon(onPressed: () async {
          if (!form.currentState!.validate()) return;
          try {
            await Supabase.instance.client.from('customer_feedback').insert({
              'user_id': user.id,
              'type': kind,
              'subject': subject.text.trim(),
              'details': details.text.trim(),
              'status': 'received',
            });
            if (dialogContext.mounted) Navigator.pop(dialogContext);
            if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Your report was submitted. You can follow it in your report history.')));
          } catch (e) {
            if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Could not submit. Please try again after the feedback database update is applied.')));
          }
        }, icon: const Icon(Icons.send), label: Text(tr('Send'))),
      ],
    )));
  }

  Future<void> _showFeedbackHistory() async {
    final user = supabaseReady ? Supabase.instance.client.auth.currentUser : null;
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please sign in with email to view your report history.')));
      return;
    }
    await showModalBottomSheet(context: context, isScrollControlled: true, builder: (sheetContext) => SafeArea(
      child: SizedBox(height: MediaQuery.of(sheetContext).size.height * .75, child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('My reports & suggestions', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: ink)),
          const SizedBox(height: 12),
          Expanded(child: FutureBuilder<List<Map<String, dynamic>>>(
            future: Supabase.instance.client.from('customer_feedback').select('id,type,subject,details,status,created_at,admin_reply').eq('user_id', user.id).order('created_at', ascending: false).limit(50),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
              if (snapshot.hasError) return Center(child: Text(tr('Could not load history. Apply the feedback database update and try again.')));
              final rows = snapshot.data ?? [];
              if (rows.isEmpty) return const Center(child: Text('No reports or suggestions yet.'));
              return ListView.separated(itemCount: rows.length, separatorBuilder: (_, __) => const Divider(), itemBuilder: (context, i) {
                final row = rows[i];
                final type = (row['type'] ?? '').toString();
                final status = (row['status'] ?? 'received').toString();
                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(type == 'suggestion' ? Icons.lightbulb_outline : Icons.report_problem_outlined, color: green),
                  title: Text((row['subject'] ?? '').toString(), style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text('${type.replaceAll('_', ' ')} • ${row['details'] ?? ''}${row['admin_reply'] == null ? '' : '\nReply: ${row['admin_reply']}'}'),
                  trailing: Chip(label: Text(status)),
                );
              });
            },
          )),
        ]),
      )),
    ));
  }

  Future<void> _showAdminSellerApplicationsPanel() async {
    if (!await _isCurrentUserAdmin()) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Admin access is required.')),
      );
      return;
    }
    if (!mounted) return;
    Future<List<Map<String, dynamic>>> loadApplications() => Supabase.instance.client
        .from('seller_applications')
        .select('id,user_id,business_name,contact_phone,location,status,admin_note,created_at,reviewed_at')
        .eq('status', 'pending')
        .order('created_at', ascending: false)
        .limit(100);
    var applicationsFuture = loadApplications();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, setSheet) => SafeArea(
          child: SizedBox(
            height: MediaQuery.of(sheetContext).size.height * .88,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    const Expanded(child: Text('Seller applications',
                      style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: ink))),
                    IconButton(
                      tooltip: 'Refresh applications',
                      onPressed: () => setSheet(() => applicationsFuture = loadApplications()),
                      icon: const Icon(Icons.refresh),
                    ),
                  ]),
                  const Text('Approve genuine sellers here. Approval automatically grants seller access.',
                    style: TextStyle(fontSize: 12, color: Colors.black54)),
                  const SizedBox(height: 12),
                  Expanded(child: FutureBuilder<List<Map<String, dynamic>>>(
                    future: applicationsFuture,
                    builder: (context, snapshot) {
                      if (snapshot.connectionState == ConnectionState.waiting) {
                        return const Center(child: CircularProgressIndicator());
                      }
                      if (snapshot.hasError) {
                        return Center(child: Text('Could not load seller applications: ${snapshot.error}'));
                      }
                      final rows = snapshot.data ?? [];
                      if (rows.isEmpty) return const Center(child: Text('No seller applications yet.'));
                      return ListView.separated(
                        itemCount: rows.length,
                        separatorBuilder: (_, __) => const Divider(height: 18),
                        itemBuilder: (context, index) {
                          final row = rows[index];
                          final status = (row['status'] ?? 'pending').toString();
                          return Card(child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Row(children: [
                                Expanded(child: Text((row['business_name'] ?? 'Seller').toString(),
                                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16))),
                                Chip(label: Text(status.toUpperCase())),
                              ]),
                              Text('Phone: ${row['contact_phone'] ?? ''}'),
                              Text('Area: ${row['location'] ?? ''}'),
                              SelectableText('Account ID: ${row['user_id'] ?? ''}',
                                style: const TextStyle(fontSize: 10, color: Colors.black54)),
                              if ((row['admin_note'] ?? '').toString().isNotEmpty)
                                Text('Admin note: ${row['admin_note']}'),
                              if (status == 'pending') ...[
                                const SizedBox(height: 10),
                                Row(children: [
                                  Expanded(child: OutlinedButton(
                                    onPressed: () async {
                                      try {
                                        await Supabase.instance.client.from('seller_applications')
                                          .update({'status': 'rejected', 'reviewed_at': DateTime.now().toUtc().toIso8601String()})
                                          .eq('id', row['id']);
                                        setSheet(() => applicationsFuture = loadApplications());
                                      } catch (e) {
                                        if (mounted) ScaffoldMessenger.of(context).showSnackBar(
                                          SnackBar(content: Text('Could not reject application: $e')));
                                      }
                                    },
                                    child: const Text('Reject'),
                                  )),
                                  const SizedBox(width: 8),
                                  Expanded(child: FilledButton.icon(
                                    onPressed: () async {
                                      try {
                                        await Supabase.instance.client.from('seller_applications')
                                          .update({'status': 'approved', 'reviewed_at': DateTime.now().toUtc().toIso8601String()})
                                          .eq('id', row['id']);
                                        setSheet(() => applicationsFuture = loadApplications());
                                        if (mounted) ScaffoldMessenger.of(context).showSnackBar(
                                          const SnackBar(content: Text('Seller approved. Seller access is now enabled.')));
                                      } catch (e) {
                                        if (mounted) ScaffoldMessenger.of(context).showSnackBar(
                                          SnackBar(content: Text('Could not approve seller: $e')));
                                      }
                                    },
                                    icon: const Icon(Icons.check_circle_outline),
                                    label: Text(tr('Approve seller')),
                                  )),
                                ]),
                              ],
                            ]),
                          ));
                        },
                      );
                    },
                  )),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _requestSellerAccess() async {
    final user = supabaseReady ? Supabase.instance.client.auth.currentUser : null;
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Sign in with your email before requesting seller access.')));
      return;
    }
    final business = TextEditingController();
    final phone = TextEditingController();
    final area = TextEditingController();
    final form = GlobalKey<FormState>();
    await showDialog(context: context, builder: (dialogContext) => AlertDialog(
      title: const Text('Become a SokoLink seller'),
      content: Form(key: form, child: SingleChildScrollView(child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('Send your details. The SokoLink team will review your request before seller access is granted.'),
          const SizedBox(height: 12),
          TextFormField(controller: business, decoration: InputDecoration(labelText: 'Name / business name'), validator: (v) => v == null || v.trim().isEmpty ? 'Enter your name or business name' : null),
          TextFormField(controller: phone, keyboardType: TextInputType.phone, decoration: InputDecoration(labelText: 'Contact phone'), validator: (v) => v == null || v.trim().length < 8 ? 'Enter a valid phone number' : null),
          TextFormField(controller: area, decoration: InputDecoration(labelText: 'City / area'), validator: (v) => v == null || v.trim().isEmpty ? 'Enter your area' : null),
        ],
      ))),
      actions: [
        TextButton(onPressed: () => Navigator.pop(dialogContext), child: Text(tr('Cancel'))),
        FilledButton(onPressed: () async {
          if (!form.currentState!.validate()) return;
          try {
            final client = Supabase.instance.client;
            final previous = await client.from('seller_applications').select('status').eq('user_id', user.id).maybeSingle();
            if (previous != null) {
              if (dialogContext.mounted) Navigator.pop(dialogContext);
              final status = (previous['status'] ?? 'pending').toString();
              if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(status == 'approved' ? 'Seller access is already approved.' : status == 'rejected' ? 'Your request was declined. Please contact support.' : 'Your seller request is awaiting review.')));
              return;
            }
            await client.from('seller_applications').insert({
              'user_id': user.id,
              'business_name': business.text.trim(),
              'contact_phone': phone.text.trim(),
              'location': area.text.trim(),
            });
            if (dialogContext.mounted) Navigator.pop(dialogContext);
            if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Seller request submitted for review.')));
          } catch (e) {
            if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not submit seller request. Please try again after the seller database update is applied.')));
          }
        }, child: const Text('Submit request')),
      ],
    ));
  }

  Future<void> _testServerConnection() async {
    if (supabaseUrl.isEmpty || supabaseAnonKey.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Supabase URL or public key is missing from this build.')));
      return;
    }
    showDialog(context:context,barrierDismissible:false,builder:(ctx)=>const AlertDialog(
      content:Row(children:[CircularProgressIndicator(),SizedBox(width:16),Expanded(child:Text('Testing internet, Supabase, and authentication service...'))]),
    ));
    final client=HttpClient()..connectionTimeout=const Duration(seconds:12);
    final results=<String>[];
    Future<void> check(String label, Uri uri, {bool withApiKey=false}) async {
      try {
        final addresses=await InternetAddress.lookup(uri.host).timeout(const Duration(seconds:12));
        final ips=addresses.map((a)=>a.address).join(', ');
        final request=await client.getUrl(uri).timeout(const Duration(seconds:12));
        if(withApiKey) request.headers.set('apikey',supabaseAnonKey);
        final response=await request.close().timeout(const Duration(seconds:15));
        final body=await response.transform(utf8.decoder).join().timeout(const Duration(seconds:8));
        results.add('$label: HTTP ${response.statusCode}\nIP: $ips\nResponse: ${body.length>250?body.substring(0,250):body}');
      } catch(e) {
        results.add('$label: FAILED\n${e.runtimeType}: $e');
      }
    }
    await check('General internet (example.com)',Uri.parse('https://example.com'));
    await check('Supabase server root',Uri.parse(supabaseUrl));
    final authSettingsUri=Uri.parse(supabaseUrl.replaceFirst(RegExp(r'/+$'), '') + '/auth/v1/settings');
    await check('Supabase Auth service + public API key',authSettingsUri,withApiKey:true);
    client.close(force:true);
    if(!mounted) return;
    Navigator.of(context,rootNavigator:true).pop();
    await showDialog(context:context,builder:(ctx)=>AlertDialog(
      title:const Text('SokoLink connection test'),
      content:SingleChildScrollView(child:SelectableText(results.join('\n\n'))),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:Text(tr('Close')))],
    ));
  }

  Future<void> _emailSignIn() async {
    final email = TextEditingController();
    final password = TextEditingController();
    final form = GlobalKey<FormState>();
    bool createAccount = false;
    bool busy = false;
    await showDialog(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setDialog)=>AlertDialog(
      title:Text(createAccount ? 'Create your SokoLink account' : 'Sign in to SokoLink'),
      content:Form(key:form,child:Column(mainAxisSize:MainAxisSize.min,children:[
        TextFormField(controller:email,keyboardType:TextInputType.emailAddress,autofillHints:const [AutofillHints.email],decoration:InputDecoration(labelText:'Email address',hintText:'name@example.com'),validator:(v)=>v==null||!v.trim().contains('@')?'Enter a valid email address':null),
        const SizedBox(height:12),
        TextFormField(controller:password,obscureText:true,autofillHints:const [AutofillHints.password],decoration:InputDecoration(labelText:'Password'),validator:(v)=>v==null||v.length<6?'Use at least 6 characters':null),
        const SizedBox(height:10),
        TextButton(onPressed:busy?null:()=>setDialog(()=>createAccount=!createAccount),child:Text(createAccount?'Already have an account? Sign in':'New to SokoLink? Create an account'))
      ])),
      actions:[TextButton(onPressed:busy?null:()=>Navigator.pop(ctx),child:Text(tr('Cancel'))),FilledButton(onPressed:busy?null:() async {
        if(!form.currentState!.validate()) return;
        setDialog(()=>busy=true);
        try {
          if(createAccount) {
            final response = await Supabase.instance.client.auth.signUp(email:email.text.trim(),password:password.text, emailRedirectTo:'sokolink://login-callback/');
            _roleFuture=null;
            if(ctx.mounted) Navigator.pop(ctx);
            if(mounted) {
              await _loadOnlineProducts();
              await _loadOnlineOrders();
              setState((){});
              final needsEmailConfirmation = response.session == null;
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(needsEmailConfirmation?'Account created. Check your email to confirm it, then sign in.':'Your SokoLink account has been created and you are signed in.')));
            }
          } else {
            await Supabase.instance.client.auth.signInWithPassword(email:email.text.trim(),password:password.text);
            _roleFuture=null;
            if(ctx.mounted) Navigator.pop(ctx);
            if(mounted) { await _loadOnlineProducts(); await _loadOnlineOrders(); setState((){}); ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('You are signed in to SokoLink.'))); }
          }
        } catch(e) {
          setDialog(()=>busy=false);
          if(mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Account sign-in failed: $e')));
        }
      },child:Text(busy?'Please wait...':createAccount?'Create account':'Sign in'))]
    )));
  }

  Future<void> _addProduct() async {
    final name=TextEditingController(),price=TextEditingController(),description=TextEditingController();
    String location=defaultCity;
    String category='Phones & Tablets',condition='Used - Good condition';
    final photos=<XFile>[]; XFile? video;
    final picker=ImagePicker(); final form=GlobalKey<FormState>();
    bool publishing=false;
    String publishStatus='Preparing your listing...';
    await showDialog(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setDialog)=>AlertDialog(
      title:const Text('Create a used-item listing'),
      content:Form(key:form,child:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
        if(publishing) Padding(padding:const EdgeInsets.only(bottom:12),child:Row(children:[const SizedBox(width:20,height:20,child:CircularProgressIndicator(strokeWidth:2)),const SizedBox(width:10),Expanded(child:Text(publishStatus,style:const TextStyle(fontSize:13,fontWeight:FontWeight.w600)))])),
        OutlinedButton.icon(onPressed:publishing?null:() async {final files=await picker.pickMultiImage(imageQuality:82,maxWidth:1600);if(files.isNotEmpty)setDialog(()=>photos.addAll(files.take(10-photos.length)));},icon:const Icon(Icons.add_photo_alternate_outlined),label:Text('Add photos (${photos.length}/10)')),
        if(photos.isNotEmpty) SizedBox(height:90,child:ListView(scrollDirection:Axis.horizontal,children:List.generate(photos.length,(i)=>Padding(padding:const EdgeInsets.only(right:8),child:Stack(children:[ClipRRect(borderRadius:BorderRadius.circular(10),child:Image.file(File(photos[i].path),width:82,height:82,fit:BoxFit.cover)),Positioned(right:0,top:0,child:InkWell(onTap:publishing?null:()=>setDialog(()=>photos.removeAt(i)),child:const CircleAvatar(radius:11,backgroundColor:Colors.black54,child:Icon(Icons.close,size:14,color:Colors.white))))]))))),
        OutlinedButton.icon(onPressed:publishing?null:() async {final f=await picker.pickVideo(source:ImageSource.gallery,maxDuration:const Duration(seconds:60));if(f!=null)setDialog(()=>video=f);},icon:const Icon(Icons.video_library_outlined),label:Text(video==null?'Add video (up to 60 seconds)':'Video selected • change video')),
        if(video!=null) Text(video!.name,style:const TextStyle(fontSize:11,color:green)),
        TextFormField(controller:name,enabled:!publishing,decoration:InputDecoration(labelText:'Item title'),validator:(v)=>v==null||v.trim().isEmpty?'Enter item title':null),
        TextFormField(controller:price,enabled:!publishing,keyboardType:TextInputType.number,inputFormatters:[ThousandsSeparatorInputFormatter()],decoration:InputDecoration(labelText:'Price (TZS)'),validator:(v)=>v==null||int.tryParse(v.replaceAll(',','').trim())==null?'Enter valid price':null),
        DropdownButtonFormField<String>(value:location,decoration:InputDecoration(labelText:'Region'),isExpanded:true,items:regions.map((v)=>DropdownMenuItem(value:v,child:Text(v))).toList(),onChanged:publishing?null:(v)=>setDialog(()=>location=v??'Dar es Salaam')),
        TextFormField(controller:description,enabled:!publishing,maxLines:3,decoration:InputDecoration(labelText:'Description')),
        const SizedBox(height:8),DropdownButtonFormField<String>(value:condition,decoration:InputDecoration(labelText:'Item condition'),items:['New','Used - Like new','Used - Excellent condition','Used - Good condition','Used - Fair condition','Needs repair'].map((v)=>DropdownMenuItem(value:v,child:Text(v))).toList(),onChanged:publishing?null:(v)=>setDialog(()=>condition=v??'Used - Good condition')),
        DropdownButtonFormField<String>(value:category,decoration:InputDecoration(labelText:'Category'),isExpanded:true,items:cats.where((v)=>v!='All').map((v)=>DropdownMenuItem(value:v,child:Text(v))).toList(),onChanged:publishing?null:(v)=>setDialog(()=>category=v??'Other')),
      ]))),
      actions:[TextButton(onPressed:publishing?null:()=>Navigator.pop(ctx),child:Text(tr('Cancel'))),FilledButton(onPressed:publishing?null:() async {
        if(!form.currentState!.validate())return;
        if(photos.isEmpty){ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('At least one real item photo is required.')));return;}
        final amount=int.parse(price.text.replaceAll(',','').trim());
        final user=supabaseReady?Supabase.instance.client.auth.currentUser:null;
        if(supabaseReady&&user==null){ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Sign in first to publish a listing.')));return;}
        setDialog(() { publishing=true; publishStatus='Checking seller access...'; });
        try{
          if(supabaseReady){
            final profile=await Supabase.instance.client.from('profiles').select('role').eq('id',user!.id).maybeSingle();
            if(profile==null||!['seller','admin','owner'].contains(profile['role'])){
              setDialog(() { publishing=false; publishStatus='Preparing your listing...'; });
              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Seller access has not yet been approved.')));
              return;
            }
            final urls=<String>[];
            for(var i=0;i<photos.length;i++){
              setDialog(()=>publishStatus='Uploading photo ${i+1} of ${photos.length}...');
              final photo=photos[i];
              final ext=photo.path.split('.').last.toLowerCase();
              final path='${user.id}/${DateTime.now().microsecondsSinceEpoch}.$ext';
              await Supabase.instance.client.storage.from('sokotena-products').uploadBinary(path,await File(photo.path).readAsBytes());
              urls.add(Supabase.instance.client.storage.from('sokotena-products').getPublicUrl(path));
            }
            String? videoUrl;
            if(video!=null){
              setDialog(()=>publishStatus='Uploading your video...');
              final ext=video!.path.split('.').last.toLowerCase();
              final path='${user.id}/videos/${DateTime.now().microsecondsSinceEpoch}.$ext';
              await Supabase.instance.client.storage.from('sokotena-products').uploadBinary(path,await File(video!.path).readAsBytes(),fileOptions:FileOptions(contentType:ext=='mov'?'video/quicktime':'video/mp4'));
              videoUrl=Supabase.instance.client.storage.from('sokotena-products').getPublicUrl(path);
            }
            setDialog(()=>publishStatus='Publishing your listing...');
            final row=await Supabase.instance.client.from('products').insert({'seller_id':user.id,'name':name.text.trim(),'category':category,'description':description.text.trim(),'price_tzs':amount,'price_amount':amount,'price_currency':currencyCode,'country_code':countryCode,'location':location,'image_url':urls.first,'image_urls':urls,'video_url':videoUrl,'condition':condition,'emoji':'🛍️','is_active':true}).select().single();
            final product=Product(row['id'].toString(),row['name'],row['category'],row['emoji'],row['price_amount'].toString(),row['location'],row['description'],imageUrl:urls.first,imageUrls:urls,videoUrl:videoUrl,condition:condition);
            setState(()=>myProducts.insert(0,product));
          }else{
            setDialog(()=>publishStatus='Saving photos on this phone...');
            final paths=await Future.wait(photos.map(_persistPickedImage));
            final product=Product('user-${DateTime.now().microsecondsSinceEpoch}',name.text.trim(),category,'🛍️',amount.toString(),location,description.text.trim(),imagePath:paths.first,imagePaths:paths,videoUrl:video?.path,condition:condition);
            setState(()=>myProducts.insert(0,product));await _saveProducts();
          }
        }catch(e){
          setDialog(() { publishing=false; publishStatus='Preparing your listing...'; });
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Publishing failed: $e')));
          return;
        }
        if(ctx.mounted)Navigator.pop(ctx);
        if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(supabaseReady?'Listing published.':'Listing saved on this phone only.')));
      },child:publishing?const SizedBox(width:20,height:20,child:CircularProgressIndicator(strokeWidth:2)):const Text('Publish listing'))]
    )));
  }}, caseSensitive: false).firstMatch(rawQuery);
    final query = locationMatch == null ? rawQuery : rawQuery.substring(0, locationMatch.start).trim();
    final searchLocation = locationMatch?.group(1)?.trim();
    final selectedCategory = category > 0 && category < cats.length ? cats[category] : null;
    if (query.isEmpty && selectedCategory == null && (searchLocation == null || searchLocation.isEmpty)) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Enter a search term, location or choose a category before saving.')));
      return;
    }
    try {
      await Supabase.instance.client.from('saved_searches').insert({
        'user_id': currentUser.id,
        'query_text': query,
        'category': selectedCategory,
        'location': searchLocation,
        'country_code': 'TZ',
      });
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Search saved. We will notify you when a matching listing is published.')));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Could not save this search. It may already exist or the service is unavailable.')));
    }
  }

  Future<void> _shareProduct(Product p) async {
    if (p.id.isEmpty || p.id.startsWith('user-')) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Only online listings can be shared with a product link.')));
      return;
    }
    final remote = p.imageUrls.isNotEmpty ? p.imageUrls : (p.imageUrl == null ? <String>[] : [p.imageUrl!]);
    final local = p.imagePaths.isNotEmpty ? p.imagePaths : (p.imagePath == null ? <String>[] : [p.imagePath!]);
    final link = 'sokolink://product/${p.id}';
    final imageLine = remote.isNotEmpty ? '\nPhoto: ${remote.first}' : '';
    final text = '${p.name}\nTZS ${money(priceOf(p))} • ${p.location}\n${p.description}\nOpen in SokoLink: $link$imageLine';
    final files = <XFile>[];
    try {
      if (local.isNotEmpty && await File(local.first).exists()) {
        files.add(XFile(local.first));
      } else if (remote.isNotEmpty) {
        final client = HttpClient()..connectionTimeout = const Duration(seconds: 10);
        try {
          final request = await client.getUrl(Uri.parse(remote.first)).timeout(const Duration(seconds: 12));
          final response = await request.close().timeout(const Duration(seconds: 15));
          if (response.statusCode == 200) {
            final bytes = await response.fold<List<int>>(<int>[], (a, b) => a..addAll(b));
            final dir = await getTemporaryDirectory();
            final file = File('${dir.path}/sokolink-share-${DateTime.now().microsecondsSinceEpoch}.jpg');
            await file.writeAsBytes(bytes, flush: true);
            files.add(XFile(file.path));
          }
        } finally { client.close(force: true); }
      }
    } catch (e) {
      debugPrint('SokoLink share image unavailable: $e');
    }
    await SharePlus.instance.share(ShareParams(
      title: 'SokoLink • ${p.name}',
      text: text,
      files: files.isEmpty ? null : files,
    ));
  }

  Widget _shop() => CustomScrollView(slivers:[
    SliverToBoxAdapter(child:_header()),
    SliverToBoxAdapter(child:MarketplacePromoBanner(language:appLanguage,onTap:(index)=>_handlePromoAction(index))),
    SliverToBoxAdapter(child:Padding(padding:const EdgeInsets.fromLTRB(20,4,20,16),child:Row(children:[
      Expanded(child:TextField(onChanged:(v)=>setState(()=>search=v),
        decoration:InputDecoration(hintText:tr('Search products...'),prefixIcon:const Icon(Icons.search,color:green),filled:true,fillColor:Colors.white,border:OutlineInputBorder(borderRadius:BorderRadius.circular(16),borderSide:BorderSide.none)))),
      const SizedBox(width:6),
      IconButton(tooltip:'Save this search and get alerts',onPressed:_saveCurrentSearch,icon:const Icon(Icons.notifications_active_outlined,color:green)),
    ]))),
    SliverToBoxAdapter(child:AnimatedWelcomeMarketplaceHero(onTap:()=>_handlePromoAction(0))),
    SliverToBoxAdapter(child:SizedBox(height:76,child:ListView.separated(padding:const EdgeInsets.fromLTRB(20,18,20,4),scrollDirection:Axis.horizontal,itemCount:cats.length,
      separatorBuilder:(_,__)=>const SizedBox(width:9),itemBuilder:(c,i)=>ChoiceChip(label:Text(cats[i]),selected:category==i,onSelected:(_)=>setState(()=>category=i),
      selectedColor:green,backgroundColor:Colors.white,labelStyle:TextStyle(color:category==i?Colors.white:ink,fontWeight:FontWeight.w600),side:BorderSide.none)))),
    SliverToBoxAdapter(child:Padding(padding:const EdgeInsets.fromLTRB(20,18,20,12),child:Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[
      const Text('Popular near you',style:TextStyle(fontSize:20,fontWeight:FontWeight.w800,color:ink)),Text('${shown.length} items',style:const TextStyle(color:Colors.black54))]))),
    SliverPadding(padding:const EdgeInsets.fromLTRB(16,0,16,8),sliver:SliverGrid(delegate:SliverChildBuilderDelegate((c,i)=>_card(shown[i]),childCount:shown.length),
      gridDelegate:const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount:2,mainAxisSpacing:12,crossAxisSpacing:12,childAspectRatio:.73))),
    if (supabaseReady && hasMoreProducts)
      SliverToBoxAdapter(child:Padding(padding:const EdgeInsets.fromLTRB(20,8,20,28),child:Center(child:OutlinedButton.icon(
        onPressed:loadingMoreProducts?null:()=>_loadOnlineProducts(loadMore:true),
        icon:loadingMoreProducts?const SizedBox(width:16,height:16,child:CircularProgressIndicator(strokeWidth:2)):const Icon(Icons.expand_more),
        label:Text(loadingMoreProducts?'Loading...':'Load more products')))))
  ]);

  Widget _productVisual(Product p) {
    final local=p.imagePaths.isNotEmpty?p.imagePaths:(p.imagePath==null?<String>[]:[p.imagePath!]);
    final remote=p.imageUrls.isNotEmpty?p.imageUrls:(p.imageUrl==null?<String>[]:[p.imageUrl!]);
    if(local.isNotEmpty && File(local.first).existsSync()) return ClipRRect(borderRadius:BorderRadius.circular(14),child:Image.file(File(local.first),width:double.infinity,height:double.infinity,fit:BoxFit.cover));
    if(remote.isNotEmpty) return ClipRRect(borderRadius:BorderRadius.circular(14),child:Image.network(remote.first,width:double.infinity,height:double.infinity,fit:BoxFit.cover,errorBuilder:(_,__,___)=>const Center(child:Icon(Icons.broken_image_outlined,size:44))));
    return const Center(child:Icon(Icons.image_not_supported_outlined,size:48,color:Colors.black38));
  }

  Widget _card(Product p) => InkWell(onTap:()=>_details(p),borderRadius:BorderRadius.circular(18),child:Container(
    decoration:BoxDecoration(color:Colors.white,borderRadius:BorderRadius.circular(18),boxShadow:[BoxShadow(color:Colors.black.withOpacity(.035),blurRadius:12,offset:const Offset(0,4))]),
    child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Expanded(child:Stack(children:[
        Container(width:double.infinity,decoration:const BoxDecoration(color:Color(0xFFF0F5FC),borderRadius:BorderRadius.vertical(top:Radius.circular(18))),
          child:_productVisual(p)),
        Positioned(left:8,bottom:8,child:Container(
          padding:const EdgeInsets.symmetric(horizontal:9,vertical:5),
          decoration:BoxDecoration(color:Colors.black.withOpacity(.72),borderRadius:BorderRadius.circular(20)),
          child:Text('${p.imagePaths.length+p.imageUrls.length==0?1:p.imagePaths.length+p.imageUrls.length} ${p.imagePaths.length+p.imageUrls.length==1?'photo':'photos'}',
            style:const TextStyle(color:Colors.white,fontSize:10,fontWeight:FontWeight.w700)))),
        if(p.videoUrl!=null && p.videoUrl!.isNotEmpty)
          Positioned(left:8,top:8,child:Container(padding:const EdgeInsets.symmetric(horizontal:8,vertical:5),
            decoration:BoxDecoration(color:green,borderRadius:BorderRadius.circular(20)),
            child:const Row(mainAxisSize:MainAxisSize.min,children:[Icon(Icons.videocam,size:13,color:Colors.white),SizedBox(width:3),Text('Video',style:TextStyle(color:Colors.white,fontSize:10,fontWeight:FontWeight.w700))]))),
        Positioned(right:5,top:5,child:IconButton(onPressed:()=>setState(()=>saved.contains(p.id)?saved.remove(p.id):saved.add(p.id)),
          icon:Icon(saved.contains(p.id)?Icons.favorite:Icons.favorite_border,color:saved.contains(p.id)?Colors.red:ink)))
      ])),
      Padding(padding:const EdgeInsets.fromLTRB(11,10,11,11),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Text(p.name,maxLines:1,overflow:TextOverflow.ellipsis,style:const TextStyle(fontWeight:FontWeight.w700,fontSize:13,color:ink)),
        Row(children:[const Icon(Icons.location_on_outlined,size:12,color:Colors.black45),Text(p.location,style:const TextStyle(fontSize:10,color:Colors.black54))]),
        const SizedBox(height:8),Row(children:[Expanded(child:Text('$currencyCode ${money(priceOf(p))}',style:const TextStyle(fontWeight:FontWeight.w900,color:green,fontSize:13))),
          InkWell(onTap:()=>add(p),borderRadius:BorderRadius.circular(10),child:Container(padding:const EdgeInsets.all(7),decoration:BoxDecoration(color:green,borderRadius:BorderRadius.circular(10)),child:const Icon(Icons.add,color:Colors.white,size:17)))])
      ]))
    ])));

  Widget _sellerInboxEntry(Product p) => FutureBuilder<Map<String, dynamic>?>(
    future: () async {
      if (!supabaseReady || p.id.isEmpty || p.id.startsWith('user-')) return null;
      return Supabase.instance.client.from('products').select('seller_id').eq('id', p.id).maybeSingle();
    }(),
    builder: (context, snapshot) {
      final currentUser = Supabase.instance.client.auth.currentUser;
      if (!supabaseReady || currentUser == null || snapshot.data?['seller_id'] != currentUser.id) {
        return const SizedBox.shrink();
      }
      return SizedBox(
        width: double.infinity,
        child: OutlinedButton.icon(
          icon: const Icon(Icons.inbox_outlined),
          label: const Text('Open seller message inbox'),
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => const SellerInboxPage()),
          ),
        ),
      );
    },
  );

  Widget _sellerRatingSection(Product p) => FutureBuilder<Map<String,dynamic>?>(
    future: () async {
      if (!supabaseReady || p.id.isEmpty || p.id.startsWith('user-')) return null;
      final product = await Supabase.instance.client.from('products').select('seller_id').eq('id',p.id).maybeSingle();
      if (product == null) return null;
      final sellerId = product['seller_id'];
      final profile = await Supabase.instance.client.from('seller_public_profiles').select('full_name').eq('id',sellerId).maybeSingle();
      final rating = await Supabase.instance.client.from('seller_rating_summary').select('average_stars,rating_count').eq('seller_id',sellerId).maybeSingle();
      final badge = await Supabase.instance.client.from('seller_verified_badges').select('seller_id').eq('seller_id',sellerId).maybeSingle();
      return <String,dynamic>{
        'seller_name': profile?['full_name'] ?? 'SokoLink seller',
        'average_stars': rating?['average_stars'],
        'rating_count': rating?['rating_count'] ?? 0,
        'is_verified': badge != null,
        'seller_id': sellerId,
      };
    }(),
    builder:(context,snapshot) {
      if (!supabaseReady || p.id.isEmpty || p.id.startsWith('user-')) return const SizedBox.shrink();
      if (snapshot.connectionState != ConnectionState.done) return const Padding(
        padding: EdgeInsets.symmetric(vertical: 8),
        child: LinearProgressIndicator(),
      );
      if (snapshot.hasError) return const Text('Seller rating is temporarily unavailable.');
      final rating=snapshot.data;
      final average=(rating?['average_stars'] as num?)?.toDouble() ?? 0;
      final count=(rating?['rating_count'] as num?)?.toInt() ?? 0;
      return Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Row(children:[
          const Icon(Icons.storefront_outlined,color:green),
          const SizedBox(width:8),
          Expanded(child:Text('Seller: ${rating?['seller_name'] ?? 'SokoLink seller'}',
            style:const TextStyle(fontWeight:FontWeight.w700))),
        ]),
        Row(children:[
          const Icon(Icons.verified_user_outlined,color:green),
          const SizedBox(width:8),
          Text(count==0?'Not rated yet':'${average.toStringAsFixed(1)} / 5  •  $count buyer ratings',
            style:const TextStyle(fontWeight:FontWeight.w700)),
        ]),
        if (rating?['is_verified'] == true)
          const Padding(padding:EdgeInsets.only(top:6),child:Chip(
            avatar:Icon(Icons.verified,color:Colors.white,size:16),
            label:Text('VERIFIED SELLER',style:TextStyle(color:Colors.white,fontWeight:FontWeight.w900,fontSize:10)),
            backgroundColor:Color(0xFF1769E0),
          )),
        if (supabaseReady && Supabase.instance.client.auth.currentUser != null)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => MarketplaceReportDialog.show(context, targetType: 'account', reportedUserId: rating?['seller_id']?.toString()),
              icon: const Icon(Icons.flag_outlined, color: Colors.deepOrange),
              label: const Text('Report seller account'),
            ),
          ),
        if(count>0) Row(children:List.generate(5,(i)=>Icon(i<average.round()?Icons.star:Icons.star_border,color:Colors.amber,size:19))),
        if(supabaseReady && Supabase.instance.client.auth.currentUser!=null)
          Align(alignment:Alignment.centerLeft,child:TextButton.icon(
            onPressed:()=>Navigator.of(context).push(MaterialPageRoute<void>(builder:(_)=>SellerRatingPage(productId:p.id,productName:p.name,languageCode:appLanguage))),
            icon:const Icon(Icons.star_rate_outlined),label:Text(tr('Rate this seller after purchase')))),
      ]);
    });

  Product _productFromRelatedRow(Map<String,dynamic> row) => Product(
    row['id'].toString(), (row['name']??'').toString(), (row['category']??'Other').toString(),
    (row['emoji']??'🛍️').toString(), (row['price_tzs']??0).toString(),
    (row['location']??'').toString(), (row['description']??'').toString(),
    imageUrl:row['image_url'] as String?,
    imageUrls:List<String>.from(row['image_urls']??(row['image_url']==null?[]:[row['image_url']])),
    videoUrl:row['video_url'] as String?, condition:row['condition'] as String?,
  );

  Widget _relatedProductStrip(String title,List<Product> items) {
    if(items.isEmpty)return const SizedBox.shrink();
    return Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Padding(padding:const EdgeInsets.only(top:18,bottom:9),child:Text(title,style:const TextStyle(fontSize:17,fontWeight:FontWeight.w900,color:ink))),
      SizedBox(height:174,child:ListView.separated(scrollDirection:Axis.horizontal,itemCount:items.length,
        separatorBuilder:(_,__)=>const SizedBox(width:10),itemBuilder:(context,index){
          final item=items[index];
          final url=item.imageUrls.isNotEmpty?item.imageUrls.first:item.imageUrl;
          return SizedBox(width:132,child:InkWell(borderRadius:BorderRadius.circular(14),onTap:(){
            Navigator.pop(context);
            Future<void>.delayed(const Duration(milliseconds:180),()=>_details(item));
          },child:Container(decoration:BoxDecoration(color:Colors.white,borderRadius:BorderRadius.circular(14),border:Border.all(color:const Color(0xFFE4EDF4)),boxShadow:[BoxShadow(color:ink.withOpacity(.06),blurRadius:9)]),
            child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
              Expanded(child:Stack(fit:StackFit.expand,children:[
                ClipRRect(borderRadius:const BorderRadius.vertical(top:Radius.circular(14)),child:url==null||url.isEmpty
                  ?const ColoredBox(color:Color(0xFFEAF3F7),child:Center(child:Text('Photo pending',style:TextStyle(fontSize:10,color:Colors.black45))))
                  :Image.network(url,fit:BoxFit.cover,errorBuilder:(_,__,___)=>const ColoredBox(color:Color(0xFFEAF3F7),child:Center(child:Text('Photo unavailable',style:TextStyle(fontSize:9,color:Colors.black45)))))),
                if(item.videoUrl!=null&&item.videoUrl!.isNotEmpty)const Positioned(right:6,top:6,child:CircleAvatar(radius:13,backgroundColor:Colors.black54,child:Icon(Icons.play_arrow,color:Colors.white,size:18))),
              ])),
              Padding(padding:const EdgeInsets.fromLTRB(8,7,8,7),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
                Text(item.name,maxLines:1,overflow:TextOverflow.ellipsis,style:const TextStyle(fontSize:11,fontWeight:FontWeight.w800,color:ink)),
                Text('TZS ${money(priceOf(item))}',maxLines:1,style:const TextStyle(fontSize:10,fontWeight:FontWeight.w900,color:green)),
              ]))
            ]))));
        })),
    ]);
  }

  Widget _relatedProductsSection(Product product) => FutureBuilder<Map<String,dynamic>>(
    future:() async {
      if(!supabaseReady||product.id.isEmpty||product.id.startsWith('user-'))return <String,dynamic>{};
      final client=Supabase.instance.client;
      final current=await client.from('products').select('seller_id').eq('id',product.id).maybeSingle();
      final similarRows=await client.from('products')
        .select('id,name,category,emoji,price_tzs,location,description,image_url,image_urls,video_url,condition')
        .eq('category',product.category).neq('id',product.id).limit(12);
      List<dynamic> sellerRows=[];
      final sellerId=current?['seller_id'];
      if(sellerId!=null) {
        sellerRows=await client.from('products')
          .select('id,name,category,emoji,price_tzs,location,description,image_url,image_urls,video_url,condition')
          .eq('seller_id',sellerId).neq('id',product.id).limit(8);
      }
      return <String,dynamic>{'similar':similarRows,'seller':sellerRows};
    }(),
    builder:(context,snapshot){
      if(!supabaseReady||product.id.startsWith('user-'))return const SizedBox.shrink();
      if(snapshot.connectionState==ConnectionState.waiting)return const Padding(padding:EdgeInsets.symmetric(vertical:18),child:Center(child:SizedBox(width:20,height:20,child:CircularProgressIndicator(strokeWidth:2))));
      if(snapshot.hasError||!snapshot.hasData)return const SizedBox.shrink();
      final data=snapshot.data!;
      final similar=(data['similar'] as List? ?? const []).map((row)=>_productFromRelatedRow(Map<String,dynamic>.from(row as Map))).toList();
      final seller=(data['seller'] as List? ?? const []).map((row)=>_productFromRelatedRow(Map<String,dynamic>.from(row as Map))).toList();
      final videos=similar.where((item)=>item.videoUrl!=null&&item.videoUrl!.isNotEmpty).toList();
      return Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        _relatedProductStrip('More from this seller',seller),
        _relatedProductStrip('Similar products',similar),
        _relatedProductStrip('Related product videos',videos),
        if(seller.isEmpty&&similar.isEmpty)const Padding(padding:EdgeInsets.only(top:12),child:Text('More matching listings will appear as sellers add products.',style:TextStyle(fontSize:12,color:Colors.black54))),
      ]);
    },
  );

  void _details(Product p) {
    if (supabaseReady && Supabase.instance.client.auth.currentUser != null && p.id.isNotEmpty && !p.id.startsWith('user-')) {
      Supabase.instance.client.rpc('record_product_view', params: {'p_product_id': p.id}).catchError((e) {
        debugPrint('SokoLink product view tracking unavailable: $e');
        return false;
      });
    }
    final local=p.imagePaths.isNotEmpty?p.imagePaths:(p.imagePath==null?<String>[]:[p.imagePath!]);
    final remote=p.imageUrls.isNotEmpty?p.imageUrls:(p.imageUrl==null?<String>[]:[p.imageUrl!]);
    final photoCount=local.length+remote.length;
    var currentPhotoIndex=0;
    showModalBottomSheet(context:context,isScrollControlled:true,shape:const RoundedRectangleBorder(borderRadius:BorderRadius.vertical(top:Radius.circular(24))),
      builder:(ctx)=>StatefulBuilder(builder:(ctx,setSheet)=>Padding(padding:const EdgeInsets.all(20),child:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.start,children:[
      if(photoCount>0)
        SizedBox(height:230,child:Stack(children:[
          PageView(
            onPageChanged:(index)=>setSheet(()=>currentPhotoIndex=index),
            children:[
              ...local.map((path)=>ClipRRect(borderRadius:BorderRadius.circular(14),child:Image.file(File(path),fit:BoxFit.cover,width:double.infinity))),
              ...remote.map((url)=>ClipRRect(borderRadius:BorderRadius.circular(14),child:Image.network(url,fit:BoxFit.cover,width:double.infinity,errorBuilder:(_,__,___)=>const Center(child:Icon(Icons.broken_image_outlined,size:45))))),
            ],
          ),
          Positioned(left:10,bottom:10,child:Container(padding:const EdgeInsets.symmetric(horizontal:10,vertical:6),
            decoration:BoxDecoration(color:Colors.black.withOpacity(.72),borderRadius:BorderRadius.circular(20)),
            child:Text('${tr('Photo')} ${(currentPhotoIndex+1).clamp(1,photoCount)} of $photoCount',style:const TextStyle(color:Colors.white,fontWeight:FontWeight.w700,fontSize:12)))),
        ])),
      if(p.videoUrl!=null && p.videoUrl!.isNotEmpty)
        Padding(padding:const EdgeInsets.only(top:8),child:Align(alignment:Alignment.centerLeft,child:Chip(avatar:const Icon(Icons.videocam,color:Colors.white,size:16),label:const Text('Video available',style:TextStyle(color:Colors.white)),backgroundColor:green))),
      
      const SizedBox(height:14),
      Text(p.name,style:const TextStyle(fontSize:22,fontWeight:FontWeight.w800,color:ink)),
      Text('TZS ${money(priceOf(p))} • ${p.location}',style:const TextStyle(color:green,fontWeight:FontWeight.bold)),
      const SizedBox(height:8),
      Text('${tr('Category:')} ${p.category}'),
      Text('${tr('Condition:')} ${p.condition == null ? tr('Not specified') : p.condition}'),
      const SizedBox(height:12),
      Text(p.description.isEmpty ? 'No additional description provided by the seller.' : p.description),
      if(p.videoUrl!=null && p.videoUrl!.isNotEmpty) Padding(padding:const EdgeInsets.only(top:16),child:ProductVideoPlayer(url:p.videoUrl!)),
      const SizedBox(height:14),
      _sellerRatingSection(p),
      _relatedProductsSection(p),
      const SizedBox(height:16),
      Container(width:double.infinity,padding:const EdgeInsets.all(12),decoration:BoxDecoration(color:const Color(0xFFFFF7E6),borderRadius:BorderRadius.circular(12)),child:Text('${tr('SAFETY NOTICE')}: Keep all communication and arrangements inside SokoLink. Do not share phone numbers, email addresses or external links, and do not pay or complete a deal outside the app. This helps protect both buyer and seller.',style:TextStyle(fontSize:12,fontWeight:FontWeight.w600))),
      const SizedBox(height:12),
      if(p.id.isNotEmpty && !p.id.startsWith('user-'))
        SizedBox(width:double.infinity,child:OutlinedButton.icon(
          onPressed:()=>_shareProduct(p),
          icon:const Icon(Icons.share_outlined),
          label:const Text('Share product • WhatsApp and more'),
        )),
      if(supabaseReady && Supabase.instance.client.auth.currentUser != null && p.id.isNotEmpty && !p.id.startsWith('user-'))
        SizedBox(width:double.infinity,child:TextButton.icon(
          onPressed:()=>MarketplaceReportDialog.show(context,targetType:'listing',productId:p.id),
          icon:const Icon(Icons.flag_outlined,color:Colors.deepOrange),
          label:const Text('Report this listing'),
        )),
      if(supabaseReady && Supabase.instance.client.auth.currentUser != null && p.id.isNotEmpty && !p.id.startsWith('user-'))
        SizedBox(width:double.infinity,child:OutlinedButton.icon(
          icon:const Icon(Icons.chat_bubble_outline),
          label:Text(tr('Chat with seller')),
          onPressed:(){
            Navigator.pop(ctx);
            Navigator.of(context).push(MaterialPageRoute<void>(builder:(_)=>ProductChatPage(productId:p.id,productName:p.name)));
          },
        )),
      _sellerInboxEntry(p),
      const SizedBox(height:8),
      SizedBox(width:double.infinity,child:FilledButton(onPressed:(){add(p);Navigator.pop(ctx);ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(tr('Added to cart'))));},child:Text(tr('Add to cart'))))
    ])))));

  }

  Widget _saved() => _simpleList('Saved products',myProducts.where((p)=>saved.contains(p.id)).toList(),'No saved products yet');
  Widget _simpleList(String title,List<Product> list,String empty) => Column(children:[
    _header(),Padding(padding:const EdgeInsets.all(20),child:Align(alignment:Alignment.centerLeft,child:Text(title,style:const TextStyle(fontSize:22,fontWeight:FontWeight.w800,color:ink)))),
    if(list.isEmpty) Expanded(child:Center(child:Text(empty,style:const TextStyle(color:Colors.black54))))
    else Expanded(child:ListView(children:list.map((p)=>ListTile(leading:Text(p.emoji,style:const TextStyle(fontSize:30)),title:Text(p.name),subtitle:Text('${formatTzs(priceOf(p))} • ${p.location}'),trailing:IconButton(icon:const Icon(Icons.add_shopping_cart,color:green),onPressed:()=>add(p)))).toList()))
  ]);

  Widget _cart() => Column(children:[
    _header(),const Padding(padding:EdgeInsets.all(20),child:Align(alignment:Alignment.centerLeft,child:Text('Your cart',style:TextStyle(fontSize:22,fontWeight:FontWeight.w800,color:ink)))),
    if(cart.isEmpty) Expanded(child:Center(child:Text(tr('Your cart is empty')))),
    if(cart.isNotEmpty) Expanded(child:ListView(children:myProducts.where((p)=>cart.containsKey(p.id)).map((p)=>ListTile(
      leading:Text(p.emoji,style:const TextStyle(fontSize:30)),
      title:Text(p.name),
      subtitle:Text('${formatTzs(priceOf(p))} each • Tap to view item and seller details'),
      onTap:()=>_details(p),
      trailing:Row(mainAxisSize:MainAxisSize.min,children:[
        IconButton(tooltip:'View item details',onPressed:()=>_details(p),icon:const Icon(Icons.info_outline,color:green)),
        IconButton(tooltip:'Decrease quantity',onPressed:()=>changeQty(p,-1),icon:const Icon(Icons.remove_circle_outline)),
        Text('${cart[p.id]}'),
        IconButton(tooltip:'Increase quantity',onPressed:()=>changeQty(p,1),icon:const Icon(Icons.add_circle_outline,color:green))
      ]))).toList())),
    if(cart.isNotEmpty) Padding(padding:const EdgeInsets.all(20),child:Column(children:[
      Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[const Text('Subtotal',style:TextStyle(fontSize:16)),Text('TZS ${money(total)}',style:const TextStyle(fontSize:18,fontWeight:FontWeight.w900,color:green))]),
      const SizedBox(height:12),SizedBox(width:double.infinity,child:FilledButton(onPressed:_checkout,child:Text(tr('Continue to checkout'))))
    ]))
  ]);

  void _checkout() {
    if (countryCode=='KE') {
      showDialog(context:context,builder:(ctx)=>AlertDialog(
        title:const Text('Kenya checkout is coming soon'),
        content:const Text('Kenya listings and KES prices are being prepared. Orders, delivery and payment in Kenya will be enabled after the Kenya payment and delivery setup is completed.'),
        actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('OK'))],
      ));
      return;
    }
    final name=TextEditingController(), phone=TextEditingController(), address=TextEditingController(), paymentReference=TextEditingController();
    final form=GlobalKey<FormState>();
    final orderImages=<XFile>[];
    var fulfillmentMethod='delivery';
    var paymentMethod='cash_on_delivery';
    var selectedRegion='Dar es Salaam';
    var selectedDistrict=regionDistricts[selectedRegion]!.first;
    var selectedWard=regionDistrictWards['$selectedRegion|$selectedDistrict']!.first;
    final picker=ImagePicker();
    var submittingOrder=false;
    var submitStatus='Submitting your order...';
    showModalBottomSheet(context:context,isScrollControlled:true,useSafeArea:true,backgroundColor:Colors.white,shape:const RoundedRectangleBorder(borderRadius:BorderRadius.vertical(top:Radius.circular(24))),
      builder:(ctx)=>StatefulBuilder(builder:(ctx,setModalState)=>AnimatedPadding(duration:const Duration(milliseconds:180),curve:Curves.easeOut,padding:EdgeInsets.fromLTRB(20,24,20,MediaQuery.of(ctx).viewInsets.bottom+24),child:Form(key:form,child:SingleChildScrollView(key:const PageStorageKey('sokolink-checkout-scroll'),keyboardDismissBehavior:ScrollViewKeyboardDismissBehavior.onDrag,child:Column(crossAxisAlignment:CrossAxisAlignment.start,mainAxisSize:MainAxisSize.min,children:[
        const Text('Checkout',style:TextStyle(fontSize:24,fontWeight:FontWeight.w900,color:ink)),
        const SizedBox(height:8),Text('Total: $currencyCode ${money(total)}',style:const TextStyle(color:green,fontWeight:FontWeight.bold)),
        const SizedBox(height:16),TextFormField(controller:name,decoration:InputDecoration(labelText:tr('Full name'),border:OutlineInputBorder()),validator:(v)=>v==null||v.trim().isEmpty?tr('Enter your name'):null),
        const SizedBox(height:12),TextFormField(controller:phone,keyboardType:TextInputType.phone,decoration:InputDecoration(labelText:tr('Phone number'),hintText:countryCode=='KE'?'+254...':'+255...',border:const OutlineInputBorder()),validator:(v)=>v==null||v.trim().length<8?tr('Enter a valid phone number'):null),
        const SizedBox(height:16),
        const Text('Delivery option',style:TextStyle(fontSize:16,fontWeight:FontWeight.w800,color:ink)),
        RadioListTile<String>(contentPadding:EdgeInsets.zero,value:'delivery',groupValue:fulfillmentMethod,title:Text(tr('Delivery to my address')),subtitle:Text(tr('Choose your region and district')),onChanged:(v)=>setModalState(()=>fulfillmentMethod=v!)),
        RadioListTile<String>(contentPadding:EdgeInsets.zero,value:'pickup',groupValue:fulfillmentMethod,title:Text(tr('Pickup from seller')),subtitle:Text(tr('I will collect the item myself')),onChanged:(v)=>setModalState(()=>fulfillmentMethod=v!)),
        if(fulfillmentMethod=='delivery') ...[
          const SizedBox(height:8),
          DropdownButtonFormField<String>(value:selectedRegion,isExpanded:true,decoration:InputDecoration(labelText:'Region (Mkoa)'),items:regions.map((v)=>DropdownMenuItem(value:v,child:Text(v))).toList(),onChanged:(v){setModalState(() { selectedRegion=v??regions.first; selectedDistrict=regionDistricts[selectedRegion]!.first; selectedWard=regionDistrictWards['$selectedRegion|$selectedDistrict']!.first; });}),
          const SizedBox(height:12),
          DropdownButtonFormField<String>(value:selectedDistrict,isExpanded:true,decoration:InputDecoration(labelText:'District / Area (Wilaya)'),items:(regionDistricts[selectedRegion]??[]).map((v)=>DropdownMenuItem(value:v,child:Text(v))).toList(),onChanged:(v){setModalState(() { selectedDistrict=v??selectedDistrict; final wards=regionDistrictWards['$selectedRegion|$selectedDistrict']??[]; selectedWard=wards.isNotEmpty?wards.first:''; });}),
          const SizedBox(height:12),
          DropdownButtonFormField<String>(value:selectedWard.isEmpty?null:selectedWard,isExpanded:true,decoration:InputDecoration(labelText:'Ward / Local area (Kata)'),items:(regionDistrictWards['$selectedRegion|$selectedDistrict']??[]).map((v)=>DropdownMenuItem(value:v,child:Text(v))).toList(),onChanged:(v)=>setModalState(()=>selectedWard=v??'')),
          const SizedBox(height:12),
          TextFormField(controller:address,maxLines:2,decoration:InputDecoration(labelText:tr('Street, neighbourhood or landmark (optional)'),hintText:tr('House number, street or nearby landmark'))),
        ] else
          const Padding(padding:EdgeInsets.symmetric(vertical:12),child:Text('No delivery address is needed for pickup.',style:TextStyle(color:Colors.black54))),
        const SizedBox(height:12),
        OutlinedButton.icon(onPressed:() async { final picked=await picker.pickMultiImage(imageQuality:82,maxWidth:1600); if(picked.isNotEmpty) { final saved=await Future.wait(picked.map(_persistPickedImage)); setModalState(() { orderImages.addAll(saved.map((path)=>XFile(path))); }); } },icon:const Icon(Icons.add_photo_alternate_outlined),label:Text('Attach photos (${orderImages.length})')),
        if(orderImages.isNotEmpty) SizedBox(height:86,child:ListView(scrollDirection:Axis.horizontal,children:orderImages.map((x)=>Padding(padding:const EdgeInsets.only(right:8),child:ClipRRect(borderRadius:BorderRadius.circular(10),child:Image.file(File(x.path),width:86,height:86,fit:BoxFit.cover)))).toList())),
        const SizedBox(height:16),
        const Text('Payment method',style:TextStyle(fontSize:16,fontWeight:FontWeight.w800,color:ink)),
        RadioListTile<String>(contentPadding:EdgeInsets.zero,value:'cash_on_delivery',groupValue:paymentMethod,title:Text(tr('Cash on delivery')),subtitle:Text(tr('Pay when you receive or collect your order.')),onChanged:(v)=>setModalState(()=>paymentMethod=v!)),
        RadioListTile<String>(contentPadding:EdgeInsets.zero,value:'nmb_bank',groupValue:paymentMethod,title:Text(tr('NMB Bank transfer')),subtitle:const Text('Account: 24710060884 • Automan Bey Company Limited'),onChanged:(v)=>setModalState(()=>paymentMethod=v!)),
        RadioListTile<String>(contentPadding:EdgeInsets.zero,value:'vodacom_lipa',groupValue:paymentMethod,title:Text(tr('Vodacom Lipa')),subtitle:const Text('Business number: 352261376 • Automan Bey Company Limited'),onChanged:(v)=>setModalState(()=>paymentMethod=v!)),
        RadioListTile<String>(contentPadding:EdgeInsets.zero,value:'mixx_by_yas',groupValue:paymentMethod,title:Text(tr('Mixx by Yas')),subtitle:const Text('Business number: 178504977 • Automan Bey Company Limited'),onChanged:(v)=>setModalState(()=>paymentMethod=v!)),
        if(paymentMethod!='cash_on_delivery') ...[
          const SizedBox(height:8),
          TextFormField(controller:paymentReference,decoration:InputDecoration(labelText:tr('Payment transaction reference (after payment)'),hintText:'Enter transaction ID / reference',border:OutlineInputBorder()),validator:(v)=>paymentMethod!='cash_on_delivery'&&(v==null||v.trim().isEmpty)?'Enter the payment reference after sending payment':null),
          const Padding(padding:EdgeInsets.only(top:6),child:Text('Your payment will be checked by the company. This app does not confirm mobile-money or bank payments automatically yet.',style:TextStyle(fontSize:12,color:Colors.black54))),
        ],
        const SizedBox(height:12),
        SizedBox(width:double.infinity,child:FilledButton(
          style:FilledButton.styleFrom(backgroundColor:green,foregroundColor:Colors.white,minimumSize:const Size.fromHeight(54),disabledBackgroundColor:green,disabledForegroundColor:Colors.white),
          onPressed:submittingOrder?null:(){
            if(!form.currentState!.validate())return;
            if(fulfillmentMethod=='delivery' && selectedWard.isEmpty){ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(tr('Please choose your ward / local area.'))));return;}
            final destination=fulfillmentMethod=='pickup'?'Pickup from seller':'Tanzania, $selectedRegion, $selectedDistrict, $selectedWard${address.text.trim().isEmpty?'':', ${address.text.trim()}'}';
            _submitOrder(ctx,form,name,phone,address,orderImages,destination,paymentMethod,paymentReference.text.trim(),(busy,status)=>setModalState((){submittingOrder=busy;submitStatus=status;}));
          },
          child:submittingOrder?Row(mainAxisAlignment:MainAxisAlignment.center,children:[const SizedBox(width:19,height:19,child:CircularProgressIndicator(strokeWidth:2.2,color:Colors.white)),const SizedBox(width:12),Flexible(child:Text(submitStatus,maxLines:1,overflow:TextOverflow.ellipsis))]):Text(paymentMethod=='cash_on_delivery'?'Place order • Cash on delivery':'Place order • Pay by ${paymentMethod=='nmb_bank'?'NMB Bank':paymentMethod=='vodacom_lipa'?'Vodacom Lipa':'Mixx by Yas'}'),
        ))
      ]))))));
  }

  Future<void> _submitOrder(BuildContext sheetContext, GlobalKey<FormState> form, TextEditingController name, TextEditingController phone, TextEditingController address, List<XFile> orderImages, String deliveryAddress, String paymentMethod, String paymentReference, void Function(bool,String) setOrderBusy) async {
    if (!form.currentState!.validate()) return;
    setOrderBusy(true,'Submitting your order...');
    if (!supabaseReady) {
      final itemSummary = myProducts.where((p)=>cart.containsKey(p.id)).map((p)=>p.name + ' x' + cart[p.id].toString()).join(', ');
      setState(() { orders.insert(0,LocalOrder('ST-' + DateTime.now().millisecondsSinceEpoch.toString(),name.text.trim(),phone.text.trim(),deliveryAddress,itemSummary,money(total),orderImages.map((x)=>x.path).toList())); cart.clear(); tab=3; });
      setOrderBusy(false,'Order saved');
      if (sheetContext.mounted) Navigator.pop(sheetContext);
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(tr('Order saved on this phone only. Online service is not active yet.'))));
      return;
    }
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(tr('Sign in from Account before placing an online order.'))));
      return;
    }
    final selected = myProducts.where((p)=>cart.containsKey(p.id)).toList();
    final uuidPattern = RegExp(r'^[0-9a-fA-F-]{36}');
    if (selected.isEmpty || selected.any((p)=>p.id.length != 36 || !uuidPattern.hasMatch(p.id))) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(tr('Please choose products published in the online marketplace.'))));
      return;
    }
    try {
      // The database creates the order and its items atomically.
      // A later photo-upload problem must not make the customer retry
      // and accidentally create a duplicate order.
      final orderId = await Supabase.instance.client.rpc('place_marketplace_order',params:{
        'p_customer_name':name.text.trim(),
        'p_customer_phone':phone.text.trim(),
        'p_delivery_address':deliveryAddress,
        'p_payment_method':paymentMethod,
        'p_payment_reference':paymentReference,
        'p_items':selected.map((p)=>{'product_id':p.id,'quantity':cart[p.id]}).toList()
      });
      setOrderBusy(true,'Generating your order reference...');
      // Read the persisted order number directly first. This uses the
      // customer's existing "read own orders" RLS policy and avoids making
      // successful order creation depend on an optional helper RPC.
      String orderNumber = '';
      try {
        final orderRow = await Supabase.instance.client
            .from('orders')
            .select('order_number')
            .eq('id', orderId.toString())
            .maybeSingle();
        orderNumber = orderRow?['order_number']?.toString() ?? '';
      } catch (readError) {
        debugPrint('SokoLink direct order number lookup failed: $readError');
      }
      // Keep compatibility with databases where the helper RPC is available.
      if (orderNumber.isEmpty) {
        try {
          final orderNumberResult = await Supabase.instance.client.rpc(
            'get_my_order_number',
            params: {'p_order_id': orderId.toString()},
          );
          orderNumber = orderNumberResult?.toString() ?? '';
        } catch (rpcError) {
          debugPrint('SokoLink order number RPC fallback failed: $rpcError');
        }
      }
      if (orderNumber.isEmpty || orderNumber == 'null') {
        throw Exception('Order was created, but its saved reference number could not be read. Check My Orders before trying again.');
      }

      var photosUploaded = true;
      if(orderImages.isNotEmpty) setOrderBusy(true,'Uploading attached photos...');
      for (final photo in orderImages) {
        try {
          final ext = photo.path.split('.').last.toLowerCase();
          final objectPath = user.id + '/' + orderId.toString() + '/' + DateTime.now().microsecondsSinceEpoch.toString() + '.' + ext;
          await Supabase.instance.client.storage.from('sokotena-order-photos').uploadBinary(objectPath,await File(photo.path).readAsBytes());
        } catch (photoError) {
          photosUploaded = false;
          debugPrint('SokoLink order photo upload failed: $photoError');
        }
      }

      final itemSummary = selected.map((p)=>p.name + ' x' + cart[p.id].toString()).join(', ');
      setOrderBusy(true,'Finishing your order...');
      setState(() { orders.insert(0,LocalOrder(orderNumber,name.text.trim(),phone.text.trim(),deliveryAddress,itemSummary,money(total),orderImages.map((x)=>x.path).toList(),online:true)); cart.clear(); tab=3; });
      await _loadOnlineOrders();
      if (sheetContext.mounted) Navigator.pop(sheetContext);
      if (mounted) {
        await showDialog<void>(
          context: context,
          barrierDismissible: false,
          builder: (dialogContext) => AlertDialog(
            title: Text(tr('Order confirmed')),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(tr('Your order reference code is:')),
                const SizedBox(height: 12),
                SelectableText(orderNumber, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: green)),
                if (!photosUploaded) ...[
                  const SizedBox(height: 12),
                  Text(tr('One or more attached photos could not be uploaded.')),
                ],
              ],
            ),
            actions: [TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('OK'))],
          ),
        );
      }
    } catch (e) {
      setOrderBusy(false,'Could not submit order');
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Order could not be submitted: ' + e.toString())));
    }
  }
  Widget _orders() {
    final orderCards = orders.map((order) {
      final photoWidgets = order.imagePaths
          .where((path) => File(path).existsSync())
          .map((path) => ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Image.file(
                  File(path),
                  width: 72,
                  height: 72,
                  fit: BoxFit.cover,
                ),
              ))
          .toList();

      return Card(
        margin: const EdgeInsets.fromLTRB(16, 4, 16, 10),
        child: InkWell(borderRadius: BorderRadius.circular(20), onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => OrderDetailsPage(order: order.details ?? {'order_number': order.number, 'customer_name': order.customer, 'customer_phone': order.phone, 'delivery_address': order.address, 'total_tzs': order.total, 'status': order.status}, translate: tr))), child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                order.number,
                style: const TextStyle(
                  fontWeight: FontWeight.w900,
                  color: green,
                ),
              ),
              Text(order.items),
              const SizedBox(height: 6),
              Text('${formatTzs(order.total)} • Cash on delivery'),
              Text('Delivery: ${order.address}'),
              Text('Contact: ${order.phone}'),
              if (photoWidgets.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: photoWidgets,
                  ),
                ),
              const SizedBox(height: 8),
              Text(
                order.online ? 'COD order — payment due on delivery.' : 'Local draft — not submitted.',
                style: TextStyle(fontSize: 11, color: Colors.deepOrange),
              ),
              if (order.online && order.id != null &&
                  const ['confirmed','preparing','out_for_delivery','completed'].contains(order.status))
                Align(
                  alignment: Alignment.centerRight,
                  child: OutlinedButton.icon(
                    onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
                      builder: (_) => OrderChatPage(orderId: order.id!, orderNumber: order.number),
                    )),
                    icon: const Icon(Icons.chat_bubble_outline),
                    label: Text(tr('Chat about this order')),
                  ),
                ),
            ],
          ),
        )),
      );
    }).toList();

    return Column(
      children: [
        _header(),
        const Padding(
          padding: EdgeInsets.all(20),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Text(
              'My orders',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: ink,
              ),
            ),
          ),
        ),
        if (orders.isEmpty)
          Expanded(
            child: Center(child: Text(tr('No orders yet'))),
          )
        else
          Expanded(
            child: ListView(children: orderCards),
          ),
      ],
    );
  }

  Future<void> _handlePromoAction(int actionIndex) async {
    if (!mounted) return;
    setState(() => tab = 4);
    var user = supabaseReady ? Supabase.instance.client.auth.currentUser : null;
    if (user == null) {
      await _emailSignIn();
      user = supabaseReady ? Supabase.instance.client.auth.currentUser : null;
      if (user == null || !mounted) return;
    }
    if (actionIndex == 0) return;
    final role = await _currentUserRole();
    if (!mounted) return;
    if (role == 'seller') {
      if (actionIndex == 3) {
        await _addProduct();
      } else {
        await _requestSuperSellerMembership();
      }
    } else if (role == 'customer') {
      await _requestSellerAccess();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Open your account to manage seller access and promotional plans.')),
      );
    }
  }

  Future<void> _requestSuperSellerMembership() async {
    final user = Supabase.instance.client.auth.currentUser;
    if (!supabaseReady || user == null) return;
    try {
      final active = await Supabase.instance.client.from('super_seller_memberships')
        .select('plan_code,ends_at').eq('seller_id', user.id).eq('status', 'active')
        .gt('ends_at', DateTime.now().toUtc().toIso8601String())
        .order('ends_at', ascending: false).limit(1).maybeSingle();
      if (active != null) {
        if (!mounted) return;
        await showDialog<void>(context: context, builder: (ctx) => AlertDialog(
          title: Text(tr('Super Seller is active')),
          content: Text('Your 5% commission waiver and featured placement are active until ${active['ends_at']}.'),
          actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: Text(tr('Close')))],
        ));
        return;
      }
      final pending = await Supabase.instance.client.from('super_seller_memberships')
        .select('id').eq('seller_id', user.id).eq('status', 'pending_review').limit(1).maybeSingle();
      if (pending != null) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Your Super Seller payment is awaiting owner review.')));
        return;
      }
    } catch (e) {
      debugPrint('Super Seller status check failed: $e');
    }
    String plan = 'super_6_months';
    String paymentMethod = 'nmb_bank';
    final reference = TextEditingController();
    final form = GlobalKey<FormState>();
    bool busy = false;
    await showDialog<void>(context: context, builder: (ctx) => StatefulBuilder(
      builder: (ctx, setDialog) => AlertDialog(
        title: Text(tr('Join Super Seller')),
        content: Form(key: form, child: SingleChildScrollView(child: Column(
          mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Your 5% platform commission is waived only after the company verifies and approves your payment.'),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              value: plan, decoration: InputDecoration(labelText: 'Membership plan'),
              items: const [
                DropdownMenuItem(value: 'super_6_months', child: Text('6 months • TZS 250,000')),
                DropdownMenuItem(value: 'super_12_months', child: Text('12 months • TZS 400,000')),
              ],
              onChanged: busy ? null : (v) => setDialog(() => plan = v ?? 'super_6_months'),
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              value: paymentMethod, decoration: InputDecoration(labelText: 'Payment method'),
              items: [
                DropdownMenuItem(value: 'nmb_bank', child: Text('NMB Bank')),
                DropdownMenuItem(value: 'vodacom_lipa', child: Text(tr('Vodacom Lipa'))),
                DropdownMenuItem(value: 'mixx_by_yas', child: Text(tr('Mixx by Yas'))),
              ],
              onChanged: busy ? null : (v) => setDialog(() => paymentMethod = v ?? 'nmb_bank'),
            ),
            const SizedBox(height: 8),
            if (paymentMethod == 'nmb_bank') const Text('NMB Account: 24710060884 • Automan Bey Company Limited', style: TextStyle(fontSize: 12)),
            if (paymentMethod == 'vodacom_lipa') const Text('Vodacom Lipa Business Number: 352261376 • Automan Bey Company Limited', style: TextStyle(fontSize: 12)),
            if (paymentMethod == 'mixx_by_yas') const Text('Mixx by Yas Business Number: 178504977 • Automan Bey Company Limited', style: TextStyle(fontSize: 12)),
            const SizedBox(height: 10),
            TextFormField(controller: reference, decoration: InputDecoration(labelText: 'Payment transaction reference'),
              validator: (v) => v == null || v.trim().length < 3 ? 'Enter the transaction reference after payment' : null),
          ],
        ))),
        actions: [
          TextButton(onPressed: busy ? null : () => Navigator.pop(ctx), child: Text(tr('Cancel'))),
          FilledButton(onPressed: busy ? null : () async {
            if (!form.currentState!.validate()) return;
            setDialog(() => busy = true);
            try {
              await Supabase.instance.client.rpc('request_super_seller_membership', params: {
                'p_plan_code': plan, 'p_payment_method': paymentMethod, 'p_payment_reference': reference.text.trim(),
              });
              if (ctx.mounted) Navigator.pop(ctx);
              if (mounted) ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Payment reference submitted. Membership starts only after owner approval.')),
              );
            } catch (e) {
              setDialog(() => busy = false);
              if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not submit membership request: $e')));
            }
          }, child: Text(busy ? 'Submitting…' : 'Submit payment reference')),
        ],
      ),
    ));
  }

  Future<void> _showSuperSellerReviewPanel() async {
    if (!await _isCurrentUserOwner()) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr('Only the company Owner can approve Super Seller payments.'))));
      return;
    }
    if (!mounted) return;
    Future<List<Map<String, dynamic>>> loadPending() async {
      final rows = await Supabase.instance.client.from('super_seller_memberships')
        .select('id,seller_id,plan_code,amount_tzs,payment_method,payment_reference')
        .eq('status', 'pending_review').order('created_at');
      return List<Map<String, dynamic>>.from(rows);
    }
    var pendingFuture = loadPending();
    await showModalBottomSheet<void>(context: context, isScrollControlled: true, builder: (sheetContext) =>
      StatefulBuilder(builder: (sheetContext, setSheet) => SafeArea(child: SizedBox(
        height: MediaQuery.of(sheetContext).size.height * .82,
        child: Padding(padding: const EdgeInsets.all(16), child: Column(
          crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Super Seller payment reviews', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: ink)),
            const SizedBox(height: 12),
            Expanded(child: FutureBuilder<List<Map<String, dynamic>>>(future: pendingFuture, builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
              if (snapshot.hasError) return Center(child: Text('Could not load requests: ${snapshot.error}'));
              final rows = snapshot.data ?? [];
              if (rows.isEmpty) return const Center(child: Text('No Super Seller payments awaiting review.'));
              return ListView.builder(itemCount: rows.length, itemBuilder: (context, index) {
                final row = rows[index];
                final duration = row['plan_code'] == 'super_12_months' ? '12 months' : '6 months';
                return Card(child: Padding(padding: const EdgeInsets.all(12), child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Seller: ${row['seller_id']}'),
                    Text('$duration • TZS ${money(row['amount_tzs'])}'),
                    Text('Method: ${row['payment_method']}'),
                    SelectableText('Reference: ${row['payment_reference']}'),
                    const SizedBox(height: 8),
                    Row(children: [
                      Expanded(child: OutlinedButton(onPressed: () async {
                        await Supabase.instance.client.rpc('admin_review_super_seller_membership', params: {
                          'p_membership_id': row['id'], 'p_approve': false, 'p_admin_note': 'Payment not verified',
                        });
                        setSheet(() => pendingFuture = loadPending());
                      }, child: const Text('Reject'))),
                      const SizedBox(width: 8),
                      Expanded(child: FilledButton(onPressed: () async {
                        await Supabase.instance.client.rpc('admin_review_super_seller_membership', params: {
                          'p_membership_id': row['id'], 'p_approve': true, 'p_admin_note': null,
                        });
                        setSheet(() => pendingFuture = loadPending());
                      }, child: const Text('Approve & activate'))),
                    ]),
                  ],
                )));
              });
            })),
          ],
        )),
      ))),
    );
  }

  Future<void> _showMyCommissions() async {
    final user = Supabase.instance.client.auth.currentUser;
    if (!supabaseReady || user == null) return;
    try {
      final rows = await Supabase.instance.client
          .from('seller_commissions')
          .select('order_id,gross_item_amount_tzs,commission_rate,commission_amount_tzs,status,created_at')
          .eq('seller_id', user.id)
          .order('created_at', ascending: false);
      int amountFor(String status) => rows
          .where((row) => row['status'] == status)
          .fold<int>(0, (sum, row) =>
              sum + (int.tryParse((row['commission_amount_tzs'] ?? 0).toString()) ?? 0));
      final payable = amountFor('payable');
      final collected = amountFor('collected');
      final reversed = amountFor('reversed');
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(tr('My seller commission')),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(tr('Standard commission: 5% of item value; delivery fees are excluded. Super Seller members are exempt while their approved membership is active. Commission is recorded after order completion; cancelled, returned or refunded orders are reversed.')),
              const SizedBox(height: 16),
              Text('Payable: TZS ${money(payable)}', style: const TextStyle(fontWeight: FontWeight.w800, color: ink)),
              const SizedBox(height: 6),
              Text('Already collected: TZS ${money(collected)}'),
              const SizedBox(height: 6),
              Text('Reversed: TZS ${money(reversed)}'),
              const SizedBox(height: 10),
              Text('Recorded order items: ${rows.length}', style: const TextStyle(color: Colors.black54, fontSize: 12)),
            ],
          ),
          actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: Text(tr('Close')))],
        ),
      );
    } catch (e) {
      debugPrint('SokoLink seller commission summary unavailable: $e');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Commission records are not available yet. Please contact SokoLink support.')),
      );
    }
  }

  Widget _account() => SingleChildScrollView(child: Column(children:[
    _header(),
    Padding(padding:const EdgeInsets.symmetric(horizontal:20,vertical:8),child:SizedBox(width:double.infinity,child:OutlinedButton.icon(onPressed:_testServerConnection,icon:const Icon(Icons.network_check),label:Text(tr('Test server connection'))))),const SizedBox(height:30),const CircleAvatar(radius:38,backgroundColor:Color(0xFFE0EFE4),child:Icon(Icons.person,color:green,size:42)),
    const SizedBox(height:12),Text(tr('Welcome to SokoLink'),style:TextStyle(fontSize:21,fontWeight:FontWeight.w800,color:ink)),
    Padding(padding:const EdgeInsets.all(12),child:Text(!supabaseReady ? 'Online account service is not configured yet.' : Supabase.instance.client.auth.currentUser == null ? 'Sign in with your email address to place orders and manage your account.' : 'Signed in: ${Supabase.instance.client.auth.currentUser!.email ?? ''}',textAlign:TextAlign.center)),
    if (supabaseReady && Supabase.instance.client.auth.currentUser == null)
      Padding(padding:const EdgeInsets.symmetric(horizontal:20),child:SizedBox(width:double.infinity,child:FilledButton.icon(onPressed:_emailSignIn,icon:const Icon(Icons.email_outlined),label:Text(tr('Sign in with email'))))),
    if (supabaseReady && Supabase.instance.client.auth.currentUser != null)
      FutureBuilder<String>(
        future:_currentUserRole(),
        builder:(context,snapshot){
          final role=snapshot.data??'';
          if(role=='customer') return Padding(
            padding:const EdgeInsets.symmetric(horizontal:20,vertical:6),
            child:SizedBox(width:double.infinity,child:FilledButton.icon(
              onPressed:_requestSellerAccess,icon:const Icon(Icons.storefront_outlined),
              label:const Text('Become a seller • Request access'))));
          if(role=='seller') return Column(children:[
            Padding(padding:const EdgeInsets.symmetric(horizontal:20,vertical:6),child:SizedBox(width:double.infinity,child:OutlinedButton.icon(onPressed:_showMyCommissions,icon:const Icon(Icons.percent),label:const Text('My seller commission • 5%')))),
            Padding(padding:const EdgeInsets.symmetric(horizontal:20,vertical:4),child:SizedBox(width:double.infinity,child:FilledButton.icon(onPressed:_requestSuperSellerMembership,icon:const Icon(Icons.workspace_premium),label:const Text('Join Super Seller • from TZS 250,000')))),
          ]);
          if(['admin','owner'].contains(role)) return Padding(padding:const EdgeInsets.symmetric(horizontal:20,vertical:6),child:SizedBox(width:double.infinity,child:OutlinedButton.icon(onPressed:_showMyCommissions,icon:const Icon(Icons.percent),label:Text(tr('Seller commission ledger')))));
          return const SizedBox.shrink();
        },
      ),
    if (supabaseReady && Supabase.instance.client.auth.currentUser != null)
      Padding(
        padding: const EdgeInsets.symmetric(horizontal:20, vertical:4),
        child: OutlinedButton.icon(
          onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const SavedSearchesPage())),
          icon: const Icon(Icons.notifications_active_outlined),
          label: const Text('Manage saved searches'),
        ),
      ),
    if (supabaseReady && Supabase.instance.client.auth.currentUser != null)
      FutureBuilder<String>(
        future: _currentUserRole(),
        builder: (context, snapshot) => snapshot.data == 'seller'
          ? Padding(
              padding: const EdgeInsets.symmetric(horizontal:20, vertical:4),
              child: FilledButton.tonalIcon(
                onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const SellerAnalyticsPage())),
                icon: const Icon(Icons.analytics_outlined),
                label: const Text('Seller performance dashboard'),
              ),
            )
          : const SizedBox.shrink(),
      ),
    if (supabaseReady && Supabase.instance.client.auth.currentUser != null)
      Padding(
        padding: const EdgeInsets.symmetric(horizontal:20),
        child: OutlinedButton.icon(
          onPressed: _isSigningOut ? null : _signOut,
          icon: _isSigningOut
              ? const SizedBox(width:18,height:18,child:CircularProgressIndicator(strokeWidth:2))
              : const Icon(Icons.logout),
          label: Text(_isSigningOut ? 'Signing out…' : tr('Sign out')),
        ),
      ),
    if (supabaseReady && Supabase.instance.client.auth.currentUser != null)
    Padding(padding:const EdgeInsets.fromLTRB(20,18,20,6),child:Align(alignment:Alignment.centerLeft,child:Text(tr('Language'),style:const TextStyle(fontWeight:FontWeight.w800,color:ink)))),
    Padding(padding:const EdgeInsets.symmetric(horizontal:20),child:DropdownButtonFormField<String>(
      value:appLanguage,decoration:InputDecoration(filled:true,fillColor:Colors.white,border:OutlineInputBorder()),
      items:const [DropdownMenuItem(value:'en',child:Text('English')),DropdownMenuItem(value:'sw',child:Text('Kiswahili')),DropdownMenuItem(value:'fr',child:Text('Français')),DropdownMenuItem(value:'ar',child:Text('العربية'))],
      onChanged:(v){if(v!=null)_setLanguage(v);}
    )),
    Padding(padding:const EdgeInsets.fromLTRB(20,18,20,6),child:Align(alignment:Alignment.centerLeft,child:Text(tr('Choose your background'),style:const TextStyle(fontWeight:FontWeight.w800,color:ink)))),
    Padding(padding:const EdgeInsets.symmetric(horizontal:20),child:Wrap(spacing:8,runSpacing:8,children:[
      ChoiceChip(label:Text(tr('Classic Tanzania')),selected:backgroundStyle==0,onSelected:(_)=>_setBackground(0),avatar:const Icon(Icons.flag,color:green)),
      ChoiceChip(label:Text(tr('Green & Blue')),selected:backgroundStyle==1,onSelected:(_)=>_setBackground(1),avatar:const Icon(Icons.palette_outlined,color:flagBlue)),
      ChoiceChip(label:Text(tr('Soft Gradient')),selected:backgroundStyle==2,onSelected:(_)=>_setBackground(2),avatar:const Icon(Icons.gradient,color:gold)),
    ])),
    const ListTile(leading:Icon(Icons.business_outlined,color:green),title:Text('AUTOMAN BEY COMPANY LIMITED')),
    ListTile(leading:const Icon(Icons.location_on_outlined,color:green),title:Text(countryName)),
    const SizedBox(height:12),
    Padding(padding:const EdgeInsets.symmetric(horizontal:20,vertical:6),child:SizedBox(width:double.infinity,child:FilledButton.icon(onPressed:_sendFeedback,icon:const Icon(Icons.campaign_outlined),label:const Text('Complaints & Suggestions / شكاوى واقتراحات')))),
    Padding(padding:const EdgeInsets.symmetric(horizontal:20,vertical:4),child:SizedBox(width:double.infinity,child:OutlinedButton.icon(onPressed:_showFeedbackHistory,icon:const Icon(Icons.history),label:const Text('My reports & suggestions / سجل الشكاوى والاقتراحات')))),
    if (supabaseReady && Supabase.instance.client.auth.currentUser != null)
      FutureBuilder<bool>(
        future: _isCurrentUserSupport(),
        builder: (context, snapshot) => snapshot.data == true
          ? Padding(
              padding: const EdgeInsets.symmetric(horizontal:20, vertical:6),
              child: SizedBox(width:double.infinity,child:FilledButton.icon(
                onPressed:_showAdminFeedbackPanel,
                icon:const Icon(Icons.support_agent),
                label:Text(tr('Support: customer complaints inbox')),
              )),
            )
          : const SizedBox.shrink(),
      ),
    if (supabaseReady && Supabase.instance.client.auth.currentUser != null)
      FutureBuilder<bool>(
        future: _isCurrentUserOwner(),
        builder: (context, snapshot) => snapshot.data == true
          ? Padding(
              padding: const EdgeInsets.symmetric(horizontal:20, vertical:6),
              child: SizedBox(width:double.infinity,child:FilledButton.icon(
                onPressed:_showOwnerTeamPanel,
                icon:const Icon(Icons.manage_accounts_outlined),
                label:const Text('Owner: manage administrators & support'),
              )),
            )
          : const SizedBox.shrink(),
      ),
    if (supabaseReady && Supabase.instance.client.auth.currentUser != null)
      FutureBuilder<bool>(
        future: _isCurrentUserAdmin(),
        builder: (context, snapshot) => snapshot.data == true
          ? Column(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal:20, vertical:6),
                  child: SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: _showAdminFeedbackPanel,
                      icon: const Icon(Icons.admin_panel_settings_outlined),
                      label: Text(tr('Admin: manage customer reports')),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal:20, vertical:6),
                  child: SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: _showAdminSellerApplicationsPanel,
                      icon: const Icon(Icons.verified_user_outlined),
                      label: Text(tr('Admin: approve seller applications')),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal:20, vertical:6),
                  child: SizedBox(
                    width: double.infinity,
                    child: FilledButton.tonalIcon(
                      onPressed: _showAdminOrdersPanel,
                      icon: const Icon(Icons.receipt_long_outlined),
                      label: Text(tr('Admin: manage orders & sales')),
                    ),
                  ),
                ),
              ],
            )
          : const SizedBox.shrink(),
      ),
    if (supabaseReady && Supabase.instance.client.auth.currentUser != null)
      FutureBuilder<bool>(
        future: _isCurrentUserOwner(),
        builder: (context, snapshot) => snapshot.data == true
          ? Padding(
              padding: const EdgeInsets.symmetric(horizontal:20, vertical:6),
              child: SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: _showAdminCommissionPanel,
                  icon: const Icon(Icons.account_balance_wallet_outlined),
                  label: const Text('Owner: approve seller commission collection'),
                ),
              ),
            )
          : const SizedBox.shrink(),
      ),

    if (supabaseReady && Supabase.instance.client.auth.currentUser != null)
      FutureBuilder<String>(
        future:_currentUserRole(),
        builder:(context,snapshot)=>['seller','admin','owner'].contains(snapshot.data)
          ? Column(children:[
              Padding(padding:const EdgeInsets.symmetric(horizontal:20),child:SizedBox(width:double.infinity,child:FilledButton.icon(onPressed:_addProduct,icon:const Icon(Icons.add_box_outlined),label:Text(tr('Add a product'))))),
              Padding(padding:const EdgeInsets.symmetric(horizontal:20,vertical:8),child:SizedBox(width:double.infinity,child:OutlinedButton.icon(onPressed:()=>setState(()=>tab=0),icon:const Icon(Icons.storefront_outlined),label:Text('View my shop (${myProducts.length} products)')))),
              const Padding(padding:EdgeInsets.all(16),child:Text('Online products are shared with customers. Seller access is granted securely by the company.',textAlign:TextAlign.center,style:TextStyle(fontSize:11,color:Colors.black54))),
            ])
          : const SizedBox.shrink(),
      )
  ]));

  Future<String> _currentUserRole() async {
    if (!supabaseReady) return 'customer';
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) return 'customer';
    try {
      final profile = await Supabase.instance.client
          .from('profiles').select('role').eq('id', user.id).maybeSingle();
      return (profile?['role'] ?? 'customer').toString();
    } catch (e) {
      debugPrint('SokoLink role check: $e');
      return 'customer';
    }
  }

  Future<bool> _isCurrentUserAdmin() async {
    final role = await _currentUserRole();
    return role == 'owner' || role == 'admin';
  }

  Future<bool> _isCurrentUserOwner() async => await _currentUserRole() == 'owner';
  Future<bool> _isCurrentUserSupport() async => await _currentUserRole() == 'support';

  Future<void> _showOwnerTeamPanel() async {
    if (!await _isCurrentUserOwner()) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Owner access is required.')),
      );
      return;
    }
    if (!mounted) return;
    final email = TextEditingController();
    String role = 'support';
    await showModalBottomSheet<void>(
      context: context, isScrollControlled: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, setSheet) => SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(16,16,16,MediaQuery.of(sheetContext).viewInsets.bottom+16),
            child: Column(mainAxisSize: MainAxisSize.min,crossAxisAlignment: CrossAxisAlignment.start,children:[
              const Text('Owner • Team access',style:TextStyle(fontSize:20,fontWeight:FontWeight.w800,color:ink)),
              const SizedBox(height:8),
              const Text('Add an existing SokoLink account as an administrator or customer-support agent. The account must already have signed in once.'),
              const SizedBox(height:10),
              const Text('Current team',style:TextStyle(fontWeight:FontWeight.w800)),
              FutureBuilder<List<dynamic>>(
                future: Supabase.instance.client.rpc('owner_list_team_members'),
                builder:(context,snapshot){
                  if(snapshot.hasError) return Text('Team list unavailable: ${snapshot.error}',style:const TextStyle(fontSize:11,color:Colors.red));
                  if(!snapshot.hasData) return const Padding(padding:EdgeInsets.all(8),child:LinearProgressIndicator());
                  final members=snapshot.data!;
                  if(members.isEmpty) return const Text('No staff accounts yet.',style:TextStyle(fontSize:12));
                  return SizedBox(height:112,child:ListView.builder(
                    itemCount:members.length,
                    itemBuilder:(context,index){
                      final member=members[index] as Map;
                      return ListTile(
                        dense:true,contentPadding:EdgeInsets.zero,
                        leading:Icon(member['role']=='owner'?Icons.workspace_premium:member['role']=='admin'?Icons.admin_panel_settings:Icons.support_agent),
                        title:Text((member['user_email']??'').toString(),style:const TextStyle(fontSize:12)),
                        subtitle:Text((member['role']??'').toString().toUpperCase(),style:const TextStyle(fontSize:10)),
                        onTap:()=>setSheet(()=>email.text=(member['user_email']??'').toString()),
                      );
                    },
                  ));
                },
              ),
              const SizedBox(height:12),
              TextField(controller:email,keyboardType:TextInputType.emailAddress,decoration:InputDecoration(labelText:'Team member login email')),
              const SizedBox(height:8),
              DropdownButtonFormField<String>(value:role,decoration:InputDecoration(labelText:'Role'),items:[
                DropdownMenuItem(value:'support',child:Text(tr('Customer support'))),
                DropdownMenuItem(value:'admin',child:Text(tr('Administrator'))),
                DropdownMenuItem(value:'customer',child:Text(tr('Remove staff access'))),
              ],onChanged:(v)=>setSheet(()=>role=v??'support')),
              const SizedBox(height:12),
              SizedBox(width:double.infinity,child:FilledButton.icon(
                onPressed:() async {
                  final address=email.text.trim();
                  if(!address.contains('@')) { ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(tr('Enter a valid account email.')))); return; }
                  try {
                    await Supabase.instance.client.rpc('owner_set_staff_role',params:{'p_user_email':address,'p_role':role});
                    if(sheetContext.mounted) Navigator.pop(sheetContext);
                    if(mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(tr('Team permissions updated.'))));
                  } catch(e) {
                    if(mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Could not update team access: $e')));
                  }
                },
                icon:const Icon(Icons.shield_outlined),label:Text(tr('Save team permissions')),
              )),
              const SizedBox(height:6),
              const Text('Only the Owner can change staff roles. The Owner role cannot be assigned from this screen.',style:TextStyle(fontSize:11,color:Colors.black54)),
            ]),
          ),
        ),
      ),
    );
  }

  Future<void> _showAdminCommissionPanel() async {
    if (!await _isCurrentUserOwner()) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr('Only the company Owner can approve financial collection.'))),
      );
      return;
    }
    if (!mounted) return;

    Future<List<Map<String, dynamic>>> loadCommissions() => Supabase.instance.client
        .from('seller_commissions')
        .select('id,order_id,seller_id,gross_item_amount_tzs,commission_amount_tzs,status,created_at')
        .order('created_at', ascending: false)
        .limit(100);

    var commissionsFuture = loadCommissions();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, setSheet) => SafeArea(
          child: SizedBox(
            height: MediaQuery.of(sheetContext).size.height * .86,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Text('Seller commission reconciliation',
                          style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: ink)),
                      ),
                      IconButton(
                        tooltip: 'Refresh commissions',
                        onPressed: () => setSheet(() => commissionsFuture = loadCommissions()),
                        icon: const Icon(Icons.refresh),
                      ),
                    ],
                  ),
                  const Text(
                    'Record a commission as collected only after the company has actually received it. This does not transfer or collect money automatically.',
                    style: TextStyle(color: Colors.black54, fontSize: 12),
                  ),
                  const SizedBox(height: 12),
                  Expanded(
                    child: FutureBuilder<List<Map<String, dynamic>>>(
                      future: commissionsFuture,
                      builder: (context, snapshot) {
                        if (snapshot.connectionState == ConnectionState.waiting) {
                          return const Center(child: CircularProgressIndicator());
                        }
                        if (snapshot.hasError) {
                          return Center(child: Text('Could not load commissions: ${snapshot.error}'));
                        }
                        final rows = snapshot.data ?? [];
                        if (rows.isEmpty) return const Center(child: Text('No commission entries yet.'));
                        return ListView.separated(
                          itemCount: rows.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 8),
                          itemBuilder: (context, index) {
                            final row = rows[index];
                            final status = (row['status'] ?? 'payable').toString();
                            return Card(
                              child: Padding(
                                padding: const EdgeInsets.all(12),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text('Order: ${row['order_id']}',
                                      style: const TextStyle(fontWeight: FontWeight.w700)),
                                    Text('Seller ID: ${row['seller_id']}',
                                      style: const TextStyle(fontSize: 11, color: Colors.black54)),
                                    Text('Sale value: ${formatTzs(row['gross_item_amount_tzs'])}'),
                                    Text('5% commission: ${formatTzs(row['commission_amount_tzs'])}',
                                      style: const TextStyle(fontWeight: FontWeight.w800, color: ink)),
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      children: [
                                        Chip(label: Text(status)),
                                        if (status == 'payable')
                                          FilledButton.tonal(
                                            onPressed: () async {
                                              final reference = TextEditingController();
                                              final savedReference = await showDialog<String>(
                                                context: sheetContext,
                                                builder: (dialogContext) => AlertDialog(
                                                  title: const Text('Record commission collection'),
                                                  content: TextField(
                                                    controller: reference,
                                                    autofocus: true,
                                                    decoration: InputDecoration(
                                                      labelText: 'Receipt / transfer reference',
                                                      hintText: 'Required',
                                                    ),
                                                  ),
                                                  actions: [
                                                    TextButton(onPressed: () => Navigator.pop(dialogContext), child: Text(tr('Cancel'))),
                                                    FilledButton(
                                                      onPressed: () {
                                                        final value = reference.text.trim();
                                                        if (value.isNotEmpty) Navigator.pop(dialogContext, value);
                                                      },
                                                      child: const Text('Confirm received'),
                                                    ),
                                                  ],
                                                ),
                                              );
                                              reference.dispose();
                                              if (savedReference == null || savedReference.trim().isEmpty) return;
                                              try {
                                                final user = Supabase.instance.client.auth.currentUser;
                                                if (user == null) throw Exception('Sign in again to continue.');
                                                final updatedRows = await Supabase.instance.client
                                                    .from('seller_commissions')
                                                    .update({
                                                      'status': 'collected',
                                                      'settled_at': DateTime.now().toUtc().toIso8601String(),
                                                      'settlement_reference': savedReference.trim(),
                                                      'collected_by': user.id,
                                                    })
                                                    .eq('id', row['id'])
                                                    .eq('status', 'payable')
                                                    .select('id');
                                                if ((updatedRows as List).isEmpty) {
                                                  throw Exception('This commission was already reconciled or is no longer payable.');
                                                }
                                                if (!mounted || !sheetContext.mounted) return;
                                                setSheet(() => commissionsFuture = loadCommissions());
                                                ScaffoldMessenger.of(context).showSnackBar(
                                                  const SnackBar(content: Text('Commission collection recorded.')),
                                                );
                                              } catch (e) {
                                                if (mounted) ScaffoldMessenger.of(context).showSnackBar(
                                                  SnackBar(content: Text('Could not record collection: $e')),
                                                );
                                              }
                                            },
                                            child: const Text('Mark collected'),
                                          ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _showAdminOrdersPanel() async {
    if (!await _isCurrentUserAdmin()) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Admin access is required.')),
      );
      return;
    }
    if (!mounted) return;
    final ownerCanReviewPayments = await _isCurrentUserOwner();

    Future<List<Map<String, dynamic>>> loadOrders() => Supabase.instance.client
        .from('orders')
        .select('id,order_number,customer_name,customer_phone,delivery_address,total_tzs,status,payment_method,payment_status,payment_reference,created_at,order_items(product_name,quantity,line_total_tzs)')
        .order('created_at', ascending: false)
        .limit(100);

    var ordersFuture = loadOrders();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, setSheet) => SafeArea(
          child: SizedBox(
            height: MediaQuery.of(sheetContext).size.height * .88,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Text('Orders & sales management',
                          style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: ink)),
                      ),
                      IconButton(
                        tooltip: 'Refresh orders',
                        onPressed: () => setSheet(() => ordersFuture = loadOrders()),
                        icon: const Icon(Icons.refresh),
                      ),
                    ],
                  ),
                  const Text(
                    'Update delivery and sale status. Commission is recorded when an eligible order is completed.',
                    style: TextStyle(color: Colors.black54, fontSize: 12),
                  ),
                  const SizedBox(height: 12),
                  Expanded(
                    child: FutureBuilder<List<Map<String, dynamic>>>(
                      future: ordersFuture,
                      builder: (context, snapshot) {
                        if (snapshot.connectionState == ConnectionState.waiting) {
                          return const Center(child: CircularProgressIndicator());
                        }
                        if (snapshot.hasError) {
                          return Center(child: Text('Could not load orders: ${snapshot.error}'));
                        }
                        final rows = snapshot.data ?? [];
                        if (rows.isEmpty) return const Center(child: Text('No orders yet.'));
                        return ListView.separated(
                          itemCount: rows.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 8),
                          itemBuilder: (context, index) {
                            final row = rows[index];
                            final status = (row['status'] ?? 'pending').toString();
                            final items = (row['order_items'] as List? ?? [])
                                .map((item) => '${item['product_name'] ?? 'Item'} × ${item['quantity'] ?? 1}')
                                .join(', ');
                            final paymentMethod = (row['payment_method'] ?? 'cash_on_delivery').toString();
                            final paymentStatus = (row['payment_status'] ?? 'unpaid').toString();
                            final reference = (row['payment_reference'] ?? '').toString();
                            return Card(
                              child: Padding(
                                padding: const EdgeInsets.all(12),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Expanded(child: Text(
                                          (row['order_number'] ?? row['id']).toString(),
                                          style: const TextStyle(fontWeight: FontWeight.w800),
                                        )),
                                        Chip(label: Text(status.replaceAll('_', ' '))),
                                      ],
                                    ),
                                    Text('${row['customer_name'] ?? ''} • ${row['customer_phone'] ?? ''}'),
                                    Text((row['delivery_address'] ?? '').toString(),
                                      style: const TextStyle(color: Colors.black54, fontSize: 12)),
                                    const SizedBox(height: 5),
                                    Text('Items: $items'),
                                    Text('Total: ${formatTzs(row['total_tzs'] ?? 0)}',
                                      style: const TextStyle(fontWeight: FontWeight.w800, color: ink)),
                                    Text('Payment: $paymentMethod • $paymentStatus',
                                      style: const TextStyle(fontSize: 12, color: Colors.black54)),
                                    if (reference.isNotEmpty)
                                      Text('Reference: $reference',
                                        style: const TextStyle(fontSize: 12, color: Colors.black54)),
                                    if (paymentStatus == 'pending_review' && ownerCanReviewPayments)
                                      Align(
                                        alignment: Alignment.centerRight,
                                        child: TextButton.icon(
                                          onPressed: () async {
                                            final verified = await showDialog<bool>(
                                              context: sheetContext,
                                              builder: (dialogContext) => AlertDialog(
                                                title: const Text('Review manual payment'),
                                                content: Text('Have you checked the payment in the company account and confirmed this reference?\n\n$reference'),
                                                actions: [
                                                  TextButton(
                                                    onPressed: () => Navigator.pop(dialogContext, false),
                                                    child: const Text('Mark not received'),
                                                  ),
                                                  FilledButton(
                                                    onPressed: () => Navigator.pop(dialogContext, true),
                                                    child: const Text('Confirm received'),
                                                  ),
                                                ],
                                              ),
                                            );
                                            if (verified == null) return;
                                            try {
                                              await Supabase.instance.client.rpc(
                                                'admin_review_order_payment',
                                                params: {'p_order_id': row['id'], 'p_mark_paid': verified},
                                              );
                                              if (!mounted || !sheetContext.mounted) return;
                                              setSheet(() => ordersFuture = loadOrders());
                                              ScaffoldMessenger.of(context).showSnackBar(
                                                SnackBar(content: Text(verified ? 'Payment verified.' : 'Payment marked as not received.')),
                                              );
                                            } catch (e) {
                                              if (mounted) ScaffoldMessenger.of(context).showSnackBar(
                                                SnackBar(content: Text('Could not review payment: $e')),
                                              );
                                            }
                                          },
                                          icon: const Icon(Icons.verified_outlined),
                                          label: const Text('Review payment reference'),
                                        ),
                                      ),
                                    const SizedBox(height: 8),
                                    Align(
                                      alignment: Alignment.centerRight,
                                      child: OutlinedButton.icon(
                                        onPressed: () async {
                                          var nextStatus = status;
                                          final selected = await showDialog<String>(
                                            context: sheetContext,
                                            builder: (dialogContext) => StatefulBuilder(
                                              builder: (dialogContext, setDialog) => AlertDialog(
                                                title: const Text('Update order status'),
                                                content: DropdownButtonFormField<String>(
                                                  value: nextStatus,
                                                  decoration: InputDecoration(labelText: 'New status'),
                                                  items: [
                                                    if (status == 'awaiting_payment')
                                                      const DropdownMenuItem(value: 'awaiting_payment', child: Text('Awaiting payment')),
                                                    const DropdownMenuItem(value: 'pending', child: Text('Pending')),
                                                    const DropdownMenuItem(value: 'confirmed', child: Text('Confirmed')),
                                                    const DropdownMenuItem(value: 'preparing', child: Text('Preparing')),
                                                    const DropdownMenuItem(value: 'out_for_delivery', child: Text('Out for delivery')),
                                                    const DropdownMenuItem(value: 'completed', child: Text('Completed')),
                                                    const DropdownMenuItem(value: 'cancelled', child: Text('Cancelled')),
                                                    const DropdownMenuItem(value: 'returned', child: Text('Returned')),
                                                    const DropdownMenuItem(value: 'refunded', child: Text('Refunded')),
                                                  ],
                                                  onChanged: (value) => setDialog(() => nextStatus = value ?? status),
                                                ),
                                                actions: [
                                                  TextButton(onPressed: () => Navigator.pop(dialogContext), child: Text(tr('Cancel'))),
                                                  FilledButton(onPressed: () => Navigator.pop(dialogContext, nextStatus), child: Text(tr('Save'))),
                                                ],
                                              ),
                                            ),
                                          );
                                          if (selected == null || selected == status) return;
                                          try {
                                            await Supabase.instance.client.rpc(
                                              'admin_update_order_status',
                                              params: {'p_order_id': row['id'], 'p_new_status': selected},
                                            );
                                            if (!mounted || !sheetContext.mounted) return;
                                            setSheet(() => ordersFuture = loadOrders());
                                            ScaffoldMessenger.of(context).showSnackBar(
                                              const SnackBar(content: Text('Order status updated.')),
                                            );
                                          } catch (e) {
                                            if (mounted) ScaffoldMessenger.of(context).showSnackBar(
                                              SnackBar(content: Text('Could not update order: $e')),
                                            );
                                          }
                                        },
                                        icon: const Icon(Icons.edit_outlined),
                                        label: Text(tr('Update status')),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _showAdminFeedbackPanel() async {
    final role = await _currentUserRole();
    if (!['owner','admin','support'].contains(role)) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Support or administrator access is required.')),
      );
      return;
    }
    if (!mounted) return;
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, setSheet) => SafeArea(
          child: SizedBox(
            height: MediaQuery.of(sheetContext).size.height * .88,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Customer complaints & suggestions',
                    style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: ink)),
                  const SizedBox(height: 6),
                  const Text('Review reports, update their status, and send a reply to the customer.',
                    style: TextStyle(color: Colors.black54, fontSize: 12)),
                  const SizedBox(height: 12),
                  Expanded(
                    child: FutureBuilder<List<Map<String, dynamic>>>(
                      future: Supabase.instance.client
                        .from('customer_feedback')
                        .select('id,user_id,type,subject,details,status,admin_reply,created_at')
                        .order('created_at', ascending: false)
                        .limit(100),
                      builder: (context, snapshot) {
                        if (snapshot.connectionState == ConnectionState.waiting) {
                          return const Center(child: CircularProgressIndicator());
                        }
                        if (snapshot.hasError) {
                          return Center(child: Text('Could not load reports: ${snapshot.error}'));
                        }
                        final rows = snapshot.data ?? [];
                        if (rows.isEmpty) return const Center(child: Text('No customer reports yet.'));
                        return ListView.separated(
                          itemCount: rows.length,
                          separatorBuilder: (_, __) => const Divider(height: 20),
                          itemBuilder: (context, index) {
                            final row = rows[index];
                            final status = (row['status'] ?? 'received').toString();
                            final type = (row['type'] ?? 'other').toString().replaceAll('_', ' ');
                            final created = DateTime.tryParse((row['created_at'] ?? '').toString());
                            return Card(
                              child: Padding(
                                padding: const EdgeInsets.all(12),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(children: [
                                      Expanded(child: Text((row['subject'] ?? '').toString(),
                                        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15))),
                                      Chip(label: Text(status.replaceAll('_', ' '))),
                                    ]),
                                    Text('${type.toUpperCase()} • Customer ID: ${row['user_id']}',
                                      style: const TextStyle(fontSize: 10, color: Colors.black54)),
                                    if (created != null)
                                      Text(created.toLocal().toString().substring(0, 16),
                                        style: const TextStyle(fontSize: 11, color: Colors.black54)),
                                    const SizedBox(height: 8),
                                    Text((row['details'] ?? '').toString()),
                                    if ((row['admin_reply'] ?? '').toString().trim().isNotEmpty) ...[
                                      const SizedBox(height: 8),
                                      Text('Previous reply: ${row['admin_reply']}',
                                        style: const TextStyle(color: green, fontWeight: FontWeight.w600)),
                                    ],
                                    const SizedBox(height: 8),
                                    Align(
                                      alignment: Alignment.centerRight,
                                      child: FilledButton.tonalIcon(
                                        onPressed: () async {
                                          final reply = TextEditingController(text: (row['admin_reply'] ?? '').toString());
                                          String nextStatus = status;
                                          final form = GlobalKey<FormState>();
                                          final saved = await showDialog<bool>(
                                            context: sheetContext,
                                            builder: (dialogContext) => StatefulBuilder(
                                              builder: (dialogContext, setDialog) => AlertDialog(
                                                title: const Text('Update customer report'),
                                                content: Form(
                                                  key: form,
                                                  child: Column(
                                                    mainAxisSize: MainAxisSize.min,
                                                    children: [
                                                      DropdownButtonFormField<String>(
                                                        value: nextStatus,
                                                        decoration: InputDecoration(labelText: 'Status'),
                                                        items: const [
                                                          DropdownMenuItem(value: 'received', child: Text('Received')),
                                                          DropdownMenuItem(value: 'under_review', child: Text('Under review')),
                                                          DropdownMenuItem(value: 'in_progress', child: Text('In progress')),
                                                          DropdownMenuItem(value: 'resolved', child: Text('Resolved')),
                                                          DropdownMenuItem(value: 'closed', child: Text('Closed')),
                                                        ],
                                                        onChanged: (value) => setDialog(() => nextStatus = value ?? 'received'),
                                                      ),
                                                      const SizedBox(height: 12),
                                                      TextFormField(
                                                        controller: reply,
                                                        maxLines: 4,
                                                        decoration: InputDecoration(labelText: 'Reply to customer'),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                                actions: [
                                                  TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: Text(tr('Cancel'))),
                                                  FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Save update')),
                                                ],
                                              ),
                                            ),
                                          );
                                          if (saved != true) return;
                                          try {
                                            await Supabase.instance.client
                                              .from('customer_feedback')
                                              .update({
                                                'status': nextStatus,
                                                'admin_reply': reply.text.trim().isEmpty ? null : reply.text.trim(),
                                                'updated_at': DateTime.now().toUtc().toIso8601String(),
                                              })
                                              .eq('id', row['id']);
                                            if (sheetContext.mounted) {
                                              setSheet(() {});
                                              ScaffoldMessenger.of(context).showSnackBar(
                                                const SnackBar(content: Text('Customer report updated.')),
                                              );
                                            }
                                          } catch (e) {
                                            if (mounted) ScaffoldMessenger.of(context).showSnackBar(
                                              SnackBar(content: Text('Update failed. Check that the latest feedback SQL migrations are applied.')),
                                            );
                                          } finally {
                                            reply.dispose();
                                          }
                                        },
                                        icon: const Icon(Icons.edit_outlined),
                                        label: Text(tr('Review / reply')),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _sendFeedback() async {
    final user = supabaseReady ? Supabase.instance.client.auth.currentUser : null;
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please sign in with email before sending a report or suggestion.')));
      return;
    }
    String kind = 'complaint';
    final subject = TextEditingController();
    final details = TextEditingController();
    final form = GlobalKey<FormState>();
    await showDialog(context: context, builder: (dialogContext) => StatefulBuilder(builder: (dialogContext, setDialog) => AlertDialog(
      title: const Text('Complaints & Suggestions'),
      content: Form(key: form, child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
        DropdownButtonFormField<String>(
          value: kind,
          decoration: InputDecoration(labelText: 'Report type'),
          items: const [
            DropdownMenuItem(value: 'complaint', child: Text('Complaint / شكوى')),
            DropdownMenuItem(value: 'suggestion', child: Text('Suggestion / اقتراح')),
            DropdownMenuItem(value: 'service_issue', child: Text('Service issue / قصور في الخدمة')),
            DropdownMenuItem(value: 'other', child: Text('Other / أخرى')),
          ],
          onChanged: (v) => setDialog(() => kind = v ?? 'complaint'),
        ),
        TextFormField(controller: subject, decoration: InputDecoration(labelText: 'Subject / عنوان البلاغ'), validator: (v) => v == null || v.trim().isEmpty ? 'Please enter a subject' : null),
        TextFormField(controller: details, maxLines: 5, decoration: InputDecoration(labelText: 'Details / التفاصيل'), validator: (v) => v == null || v.trim().length < 10 ? 'Please add more details (at least 10 characters)' : null),
      ]))),
      actions: [
        TextButton(onPressed: () => Navigator.pop(dialogContext), child: Text(tr('Cancel'))),
        FilledButton.icon(onPressed: () async {
          if (!form.currentState!.validate()) return;
          try {
            await Supabase.instance.client.from('customer_feedback').insert({
              'user_id': user.id,
              'type': kind,
              'subject': subject.text.trim(),
              'details': details.text.trim(),
              'status': 'received',
            });
            if (dialogContext.mounted) Navigator.pop(dialogContext);
            if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Your report was submitted. You can follow it in your report history.')));
          } catch (e) {
            if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Could not submit. Please try again after the feedback database update is applied.')));
          }
        }, icon: const Icon(Icons.send), label: Text(tr('Send'))),
      ],
    )));
  }

  Future<void> _showFeedbackHistory() async {
    final user = supabaseReady ? Supabase.instance.client.auth.currentUser : null;
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please sign in with email to view your report history.')));
      return;
    }
    await showModalBottomSheet(context: context, isScrollControlled: true, builder: (sheetContext) => SafeArea(
      child: SizedBox(height: MediaQuery.of(sheetContext).size.height * .75, child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('My reports & suggestions', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: ink)),
          const SizedBox(height: 12),
          Expanded(child: FutureBuilder<List<Map<String, dynamic>>>(
            future: Supabase.instance.client.from('customer_feedback').select('id,type,subject,details,status,created_at,admin_reply').eq('user_id', user.id).order('created_at', ascending: false).limit(50),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
              if (snapshot.hasError) return Center(child: Text(tr('Could not load history. Apply the feedback database update and try again.')));
              final rows = snapshot.data ?? [];
              if (rows.isEmpty) return const Center(child: Text('No reports or suggestions yet.'));
              return ListView.separated(itemCount: rows.length, separatorBuilder: (_, __) => const Divider(), itemBuilder: (context, i) {
                final row = rows[i];
                final type = (row['type'] ?? '').toString();
                final status = (row['status'] ?? 'received').toString();
                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(type == 'suggestion' ? Icons.lightbulb_outline : Icons.report_problem_outlined, color: green),
                  title: Text((row['subject'] ?? '').toString(), style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text('${type.replaceAll('_', ' ')} • ${row['details'] ?? ''}${row['admin_reply'] == null ? '' : '\nReply: ${row['admin_reply']}'}'),
                  trailing: Chip(label: Text(status)),
                );
              });
            },
          )),
        ]),
      )),
    ));
  }

  Future<void> _showAdminSellerApplicationsPanel() async {
    if (!await _isCurrentUserAdmin()) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Admin access is required.')),
      );
      return;
    }
    if (!mounted) return;
    Future<List<Map<String, dynamic>>> loadApplications() => Supabase.instance.client
        .from('seller_applications')
        .select('id,user_id,business_name,contact_phone,location,status,admin_note,created_at,reviewed_at')
        .eq('status', 'pending')
        .order('created_at', ascending: false)
        .limit(100);
    var applicationsFuture = loadApplications();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, setSheet) => SafeArea(
          child: SizedBox(
            height: MediaQuery.of(sheetContext).size.height * .88,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    const Expanded(child: Text('Seller applications',
                      style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: ink))),
                    IconButton(
                      tooltip: 'Refresh applications',
                      onPressed: () => setSheet(() => applicationsFuture = loadApplications()),
                      icon: const Icon(Icons.refresh),
                    ),
                  ]),
                  const Text('Approve genuine sellers here. Approval automatically grants seller access.',
                    style: TextStyle(fontSize: 12, color: Colors.black54)),
                  const SizedBox(height: 12),
                  Expanded(child: FutureBuilder<List<Map<String, dynamic>>>(
                    future: applicationsFuture,
                    builder: (context, snapshot) {
                      if (snapshot.connectionState == ConnectionState.waiting) {
                        return const Center(child: CircularProgressIndicator());
                      }
                      if (snapshot.hasError) {
                        return Center(child: Text('Could not load seller applications: ${snapshot.error}'));
                      }
                      final rows = snapshot.data ?? [];
                      if (rows.isEmpty) return const Center(child: Text('No seller applications yet.'));
                      return ListView.separated(
                        itemCount: rows.length,
                        separatorBuilder: (_, __) => const Divider(height: 18),
                        itemBuilder: (context, index) {
                          final row = rows[index];
                          final status = (row['status'] ?? 'pending').toString();
                          return Card(child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Row(children: [
                                Expanded(child: Text((row['business_name'] ?? 'Seller').toString(),
                                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16))),
                                Chip(label: Text(status.toUpperCase())),
                              ]),
                              Text('Phone: ${row['contact_phone'] ?? ''}'),
                              Text('Area: ${row['location'] ?? ''}'),
                              SelectableText('Account ID: ${row['user_id'] ?? ''}',
                                style: const TextStyle(fontSize: 10, color: Colors.black54)),
                              if ((row['admin_note'] ?? '').toString().isNotEmpty)
                                Text('Admin note: ${row['admin_note']}'),
                              if (status == 'pending') ...[
                                const SizedBox(height: 10),
                                Row(children: [
                                  Expanded(child: OutlinedButton(
                                    onPressed: () async {
                                      try {
                                        await Supabase.instance.client.from('seller_applications')
                                          .update({'status': 'rejected', 'reviewed_at': DateTime.now().toUtc().toIso8601String()})
                                          .eq('id', row['id']);
                                        setSheet(() => applicationsFuture = loadApplications());
                                      } catch (e) {
                                        if (mounted) ScaffoldMessenger.of(context).showSnackBar(
                                          SnackBar(content: Text('Could not reject application: $e')));
                                      }
                                    },
                                    child: const Text('Reject'),
                                  )),
                                  const SizedBox(width: 8),
                                  Expanded(child: FilledButton.icon(
                                    onPressed: () async {
                                      try {
                                        await Supabase.instance.client.from('seller_applications')
                                          .update({'status': 'approved', 'reviewed_at': DateTime.now().toUtc().toIso8601String()})
                                          .eq('id', row['id']);
                                        setSheet(() => applicationsFuture = loadApplications());
                                        if (mounted) ScaffoldMessenger.of(context).showSnackBar(
                                          const SnackBar(content: Text('Seller approved. Seller access is now enabled.')));
                                      } catch (e) {
                                        if (mounted) ScaffoldMessenger.of(context).showSnackBar(
                                          SnackBar(content: Text('Could not approve seller: $e')));
                                      }
                                    },
                                    icon: const Icon(Icons.check_circle_outline),
                                    label: Text(tr('Approve seller')),
                                  )),
                                ]),
                              ],
                            ]),
                          ));
                        },
                      );
                    },
                  )),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _requestSellerAccess() async {
    final user = supabaseReady ? Supabase.instance.client.auth.currentUser : null;
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Sign in with your email before requesting seller access.')));
      return;
    }
    final business = TextEditingController();
    final phone = TextEditingController();
    final area = TextEditingController();
    final form = GlobalKey<FormState>();
    await showDialog(context: context, builder: (dialogContext) => AlertDialog(
      title: const Text('Become a SokoLink seller'),
      content: Form(key: form, child: SingleChildScrollView(child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('Send your details. The SokoLink team will review your request before seller access is granted.'),
          const SizedBox(height: 12),
          TextFormField(controller: business, decoration: InputDecoration(labelText: 'Name / business name'), validator: (v) => v == null || v.trim().isEmpty ? 'Enter your name or business name' : null),
          TextFormField(controller: phone, keyboardType: TextInputType.phone, decoration: InputDecoration(labelText: 'Contact phone'), validator: (v) => v == null || v.trim().length < 8 ? 'Enter a valid phone number' : null),
          TextFormField(controller: area, decoration: InputDecoration(labelText: 'City / area'), validator: (v) => v == null || v.trim().isEmpty ? 'Enter your area' : null),
        ],
      ))),
      actions: [
        TextButton(onPressed: () => Navigator.pop(dialogContext), child: Text(tr('Cancel'))),
        FilledButton(onPressed: () async {
          if (!form.currentState!.validate()) return;
          try {
            final client = Supabase.instance.client;
            final previous = await client.from('seller_applications').select('status').eq('user_id', user.id).maybeSingle();
            if (previous != null) {
              if (dialogContext.mounted) Navigator.pop(dialogContext);
              final status = (previous['status'] ?? 'pending').toString();
              if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(status == 'approved' ? 'Seller access is already approved.' : status == 'rejected' ? 'Your request was declined. Please contact support.' : 'Your seller request is awaiting review.')));
              return;
            }
            await client.from('seller_applications').insert({
              'user_id': user.id,
              'business_name': business.text.trim(),
              'contact_phone': phone.text.trim(),
              'location': area.text.trim(),
            });
            if (dialogContext.mounted) Navigator.pop(dialogContext);
            if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Seller request submitted for review.')));
          } catch (e) {
            if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not submit seller request. Please try again after the seller database update is applied.')));
          }
        }, child: const Text('Submit request')),
      ],
    ));
  }

  Future<void> _testServerConnection() async {
    if (supabaseUrl.isEmpty || supabaseAnonKey.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Supabase URL or public key is missing from this build.')));
      return;
    }
    showDialog(context:context,barrierDismissible:false,builder:(ctx)=>const AlertDialog(
      content:Row(children:[CircularProgressIndicator(),SizedBox(width:16),Expanded(child:Text('Testing internet, Supabase, and authentication service...'))]),
    ));
    final client=HttpClient()..connectionTimeout=const Duration(seconds:12);
    final results=<String>[];
    Future<void> check(String label, Uri uri, {bool withApiKey=false}) async {
      try {
        final addresses=await InternetAddress.lookup(uri.host).timeout(const Duration(seconds:12));
        final ips=addresses.map((a)=>a.address).join(', ');
        final request=await client.getUrl(uri).timeout(const Duration(seconds:12));
        if(withApiKey) request.headers.set('apikey',supabaseAnonKey);
        final response=await request.close().timeout(const Duration(seconds:15));
        final body=await response.transform(utf8.decoder).join().timeout(const Duration(seconds:8));
        results.add('$label: HTTP ${response.statusCode}\nIP: $ips\nResponse: ${body.length>250?body.substring(0,250):body}');
      } catch(e) {
        results.add('$label: FAILED\n${e.runtimeType}: $e');
      }
    }
    await check('General internet (example.com)',Uri.parse('https://example.com'));
    await check('Supabase server root',Uri.parse(supabaseUrl));
    final authSettingsUri=Uri.parse(supabaseUrl.replaceFirst(RegExp(r'/+$'), '') + '/auth/v1/settings');
    await check('Supabase Auth service + public API key',authSettingsUri,withApiKey:true);
    client.close(force:true);
    if(!mounted) return;
    Navigator.of(context,rootNavigator:true).pop();
    await showDialog(context:context,builder:(ctx)=>AlertDialog(
      title:const Text('SokoLink connection test'),
      content:SingleChildScrollView(child:SelectableText(results.join('\n\n'))),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:Text(tr('Close')))],
    ));
  }

  Future<void> _emailSignIn() async {
    final email = TextEditingController();
    final password = TextEditingController();
    final form = GlobalKey<FormState>();
    bool createAccount = false;
    bool busy = false;
    await showDialog(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setDialog)=>AlertDialog(
      title:Text(createAccount ? 'Create your SokoLink account' : 'Sign in to SokoLink'),
      content:Form(key:form,child:Column(mainAxisSize:MainAxisSize.min,children:[
        TextFormField(controller:email,keyboardType:TextInputType.emailAddress,autofillHints:const [AutofillHints.email],decoration:InputDecoration(labelText:'Email address',hintText:'name@example.com'),validator:(v)=>v==null||!v.trim().contains('@')?'Enter a valid email address':null),
        const SizedBox(height:12),
        TextFormField(controller:password,obscureText:true,autofillHints:const [AutofillHints.password],decoration:InputDecoration(labelText:'Password'),validator:(v)=>v==null||v.length<6?'Use at least 6 characters':null),
        const SizedBox(height:10),
        TextButton(onPressed:busy?null:()=>setDialog(()=>createAccount=!createAccount),child:Text(createAccount?'Already have an account? Sign in':'New to SokoLink? Create an account'))
      ])),
      actions:[TextButton(onPressed:busy?null:()=>Navigator.pop(ctx),child:Text(tr('Cancel'))),FilledButton(onPressed:busy?null:() async {
        if(!form.currentState!.validate()) return;
        setDialog(()=>busy=true);
        try {
          if(createAccount) {
            final response = await Supabase.instance.client.auth.signUp(email:email.text.trim(),password:password.text, emailRedirectTo:'sokolink://login-callback/');
            _roleFuture=null;
            if(ctx.mounted) Navigator.pop(ctx);
            if(mounted) {
              await _loadOnlineProducts();
              await _loadOnlineOrders();
              setState((){});
              final needsEmailConfirmation = response.session == null;
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(needsEmailConfirmation?'Account created. Check your email to confirm it, then sign in.':'Your SokoLink account has been created and you are signed in.')));
            }
          } else {
            await Supabase.instance.client.auth.signInWithPassword(email:email.text.trim(),password:password.text);
            _roleFuture=null;
            if(ctx.mounted) Navigator.pop(ctx);
            if(mounted) { await _loadOnlineProducts(); await _loadOnlineOrders(); setState((){}); ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('You are signed in to SokoLink.'))); }
          }
        } catch(e) {
          setDialog(()=>busy=false);
          if(mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Account sign-in failed: $e')));
        }
      },child:Text(busy?'Please wait...':createAccount?'Create account':'Sign in'))]
    )));
  }

  Future<void> _addProduct() async {
    final name=TextEditingController(),price=TextEditingController(),description=TextEditingController();
    String location=defaultCity;
    String category='Phones & Tablets',condition='Used - Good condition';
    final photos=<XFile>[]; XFile? video;
    final picker=ImagePicker(); final form=GlobalKey<FormState>();
    bool publishing=false;
    String publishStatus='Preparing your listing...';
    await showDialog(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setDialog)=>AlertDialog(
      title:const Text('Create a used-item listing'),
      content:Form(key:form,child:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
        if(publishing) Padding(padding:const EdgeInsets.only(bottom:12),child:Row(children:[const SizedBox(width:20,height:20,child:CircularProgressIndicator(strokeWidth:2)),const SizedBox(width:10),Expanded(child:Text(publishStatus,style:const TextStyle(fontSize:13,fontWeight:FontWeight.w600)))])),
        OutlinedButton.icon(onPressed:publishing?null:() async {final files=await picker.pickMultiImage(imageQuality:82,maxWidth:1600);if(files.isNotEmpty)setDialog(()=>photos.addAll(files.take(10-photos.length)));},icon:const Icon(Icons.add_photo_alternate_outlined),label:Text('Add photos (${photos.length}/10)')),
        if(photos.isNotEmpty) SizedBox(height:90,child:ListView(scrollDirection:Axis.horizontal,children:List.generate(photos.length,(i)=>Padding(padding:const EdgeInsets.only(right:8),child:Stack(children:[ClipRRect(borderRadius:BorderRadius.circular(10),child:Image.file(File(photos[i].path),width:82,height:82,fit:BoxFit.cover)),Positioned(right:0,top:0,child:InkWell(onTap:publishing?null:()=>setDialog(()=>photos.removeAt(i)),child:const CircleAvatar(radius:11,backgroundColor:Colors.black54,child:Icon(Icons.close,size:14,color:Colors.white))))]))))),
        OutlinedButton.icon(onPressed:publishing?null:() async {final f=await picker.pickVideo(source:ImageSource.gallery,maxDuration:const Duration(seconds:60));if(f!=null)setDialog(()=>video=f);},icon:const Icon(Icons.video_library_outlined),label:Text(video==null?'Add video (up to 60 seconds)':'Video selected • change video')),
        if(video!=null) Text(video!.name,style:const TextStyle(fontSize:11,color:green)),
        TextFormField(controller:name,enabled:!publishing,decoration:InputDecoration(labelText:'Item title'),validator:(v)=>v==null||v.trim().isEmpty?'Enter item title':null),
        TextFormField(controller:price,enabled:!publishing,keyboardType:TextInputType.number,inputFormatters:[ThousandsSeparatorInputFormatter()],decoration:InputDecoration(labelText:'Price (TZS)'),validator:(v)=>v==null||int.tryParse(v.replaceAll(',','').trim())==null?'Enter valid price':null),
        DropdownButtonFormField<String>(value:location,decoration:InputDecoration(labelText:'Region'),isExpanded:true,items:regions.map((v)=>DropdownMenuItem(value:v,child:Text(v))).toList(),onChanged:publishing?null:(v)=>setDialog(()=>location=v??'Dar es Salaam')),
        TextFormField(controller:description,enabled:!publishing,maxLines:3,decoration:InputDecoration(labelText:'Description')),
        const SizedBox(height:8),DropdownButtonFormField<String>(value:condition,decoration:InputDecoration(labelText:'Item condition'),items:['New','Used - Like new','Used - Excellent condition','Used - Good condition','Used - Fair condition','Needs repair'].map((v)=>DropdownMenuItem(value:v,child:Text(v))).toList(),onChanged:publishing?null:(v)=>setDialog(()=>condition=v??'Used - Good condition')),
        DropdownButtonFormField<String>(value:category,decoration:InputDecoration(labelText:'Category'),isExpanded:true,items:cats.where((v)=>v!='All').map((v)=>DropdownMenuItem(value:v,child:Text(v))).toList(),onChanged:publishing?null:(v)=>setDialog(()=>category=v??'Other')),
      ]))),
      actions:[TextButton(onPressed:publishing?null:()=>Navigator.pop(ctx),child:Text(tr('Cancel'))),FilledButton(onPressed:publishing?null:() async {
        if(!form.currentState!.validate())return;
        if(photos.isEmpty){ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('At least one real item photo is required.')));return;}
        final amount=int.parse(price.text.replaceAll(',','').trim());
        final user=supabaseReady?Supabase.instance.client.auth.currentUser:null;
        if(supabaseReady&&user==null){ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Sign in first to publish a listing.')));return;}
        setDialog(() { publishing=true; publishStatus='Checking seller access...'; });
        try{
          if(supabaseReady){
            final profile=await Supabase.instance.client.from('profiles').select('role').eq('id',user!.id).maybeSingle();
            if(profile==null||!['seller','admin','owner'].contains(profile['role'])){
              setDialog(() { publishing=false; publishStatus='Preparing your listing...'; });
              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Seller access has not yet been approved.')));
              return;
            }
            final urls=<String>[];
            for(var i=0;i<photos.length;i++){
              setDialog(()=>publishStatus='Uploading photo ${i+1} of ${photos.length}...');
              final photo=photos[i];
              final ext=photo.path.split('.').last.toLowerCase();
              final path='${user.id}/${DateTime.now().microsecondsSinceEpoch}.$ext';
              await Supabase.instance.client.storage.from('sokotena-products').uploadBinary(path,await File(photo.path).readAsBytes());
              urls.add(Supabase.instance.client.storage.from('sokotena-products').getPublicUrl(path));
            }
            String? videoUrl;
            if(video!=null){
              setDialog(()=>publishStatus='Uploading your video...');
              final ext=video!.path.split('.').last.toLowerCase();
              final path='${user.id}/videos/${DateTime.now().microsecondsSinceEpoch}.$ext';
              await Supabase.instance.client.storage.from('sokotena-products').uploadBinary(path,await File(video!.path).readAsBytes(),fileOptions:FileOptions(contentType:ext=='mov'?'video/quicktime':'video/mp4'));
              videoUrl=Supabase.instance.client.storage.from('sokotena-products').getPublicUrl(path);
            }
            setDialog(()=>publishStatus='Publishing your listing...');
            final row=await Supabase.instance.client.from('products').insert({'seller_id':user.id,'name':name.text.trim(),'category':category,'description':description.text.trim(),'price_tzs':amount,'price_amount':amount,'price_currency':currencyCode,'country_code':countryCode,'location':location,'image_url':urls.first,'image_urls':urls,'video_url':videoUrl,'condition':condition,'emoji':'🛍️','is_active':true}).select().single();
            final product=Product(row['id'].toString(),row['name'],row['category'],row['emoji'],row['price_amount'].toString(),row['location'],row['description'],imageUrl:urls.first,imageUrls:urls,videoUrl:videoUrl,condition:condition);
            setState(()=>myProducts.insert(0,product));
          }else{
            setDialog(()=>publishStatus='Saving photos on this phone...');
            final paths=await Future.wait(photos.map(_persistPickedImage));
            final product=Product('user-${DateTime.now().microsecondsSinceEpoch}',name.text.trim(),category,'🛍️',amount.toString(),location,description.text.trim(),imagePath:paths.first,imagePaths:paths,videoUrl:video?.path,condition:condition);
            setState(()=>myProducts.insert(0,product));await _saveProducts();
          }
        }catch(e){
          setDialog(() { publishing=false; publishStatus='Preparing your listing...'; });
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Publishing failed: $e')));
          return;
        }
        if(ctx.mounted)Navigator.pop(ctx);
        if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(supabaseReady?'Listing published.':'Listing saved on this phone only.')));
      },child:publishing?const SizedBox(width:20,height:20,child:CircularProgressIndicator(strokeWidth:2)):const Text('Publish listing'))]
    )));
  }}