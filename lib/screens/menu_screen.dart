import 'package:flutter/material.dart';

import '../theme.dart';
import '../widgets/jester_button.dart';
import 'game_screen.dart';
import 'webview_screen.dart';

class MenuScreen extends StatelessWidget {
  const MenuScreen({super.key});

  static const _privacyUrl = 'https://chaosjesters.com/privacy-policy.html';
  static const _supportUrl = 'https://chaosjesters.com/support.html';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset('assets/bg.webp', fit: BoxFit.cover),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Colors.black54, Colors.transparent, Colors.black87],
              ),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 28),
              child: Column(
                children: [
                  const Spacer(flex: 2),
                  Image.asset(
                    'assets/logo.webp',
                    width: MediaQuery.of(context).size.width * 0.82,
                  ),
                  const Spacer(flex: 1),
                  Flexible(
                    flex: 5,
                    child: Image.asset(
                      'assets/jester_character.webp',
                      fit: BoxFit.contain,
                    ),
                  ),
                  const Spacer(flex: 1),
                  JesterButton(
                    label: 'PLAY',
                    gradient: JesterColors.goldButton,
                    onTap: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const GameScreen(),
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: JesterButton(
                          label: 'PRIVACY',
                          gradient: JesterColors.purpleButton,
                          fontSize: 18,
                          onTap: () => _openWeb(
                            context,
                            'Privacy Policy',
                            _privacyUrl,
                          ),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: JesterButton(
                          label: 'SUPPORT',
                          gradient: JesterColors.purpleButton,
                          fontSize: 18,
                          onTap: () => _openWeb(
                            context,
                            'Support',
                            _supportUrl,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const Spacer(flex: 1),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _openWeb(BuildContext context, String title, String url) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => WebViewScreen(title: title, url: url),
      ),
    );
  }
}
