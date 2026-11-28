
import 'package:flutter/material.dart';

class SplashPage extends StatelessWidget {
  const SplashPage({super.key});

  // Menampilkan logo dan animasi nama aplikasi.
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Stack(
          alignment: Alignment.center,
          children: [
            // Mempertahankan posisi logo di tengah layar.
            Center(
              child: Image.asset(
                'assets/images/app_icon.png',
                width: 150,
                height: 150,
                fit: BoxFit.contain,
              ),
            ),

            // Menampilkan nama aplikasi secara bertahap.
            Center(
              child: Transform.translate(
                offset: const Offset(0, 105),
                child: TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0.0, end: 1.0),
                  duration: const Duration(milliseconds: 450),
                  curve: Curves.easeOut,
                  builder: (context, value, child) {
                    return Opacity(
                      opacity: value,
                      child: child,
                    );
                  },
                  child: const Text(
                    'Early Fire',
                    style: TextStyle(
                      fontSize: 36,
                      fontWeight: FontWeight.w900,
                      color: Color(0xFFCC0000),
                      letterSpacing: -0.5,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
