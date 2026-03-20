import 'dart:math' as math;
import 'package:flutter/material.dart';

import '../../app/app_theme.dart';
import '../../widgets/glass_card.dart';
import '../../widgets/header_bar.dart';

class MyPassPage extends StatelessWidget {
  const MyPassPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const HeaderBar(title: 'My Pass'),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Pass card
          const _PassCard(),
          const SizedBox(height: 14),

          // Days remaining
          GlassCard(
            child: Column(children: [
              const Text('24', style: TextStyle(
                fontSize: 40, fontWeight: FontWeight.w900, color: SkiColors.ice, height: 1,
              )),
              const SizedBox(height: 4),
              Text('days remaining this season', style: TextStyle(
                fontSize: 12, fontWeight: FontWeight.w600, color: SkiColors.text2,
              )),
            ]),
          ),
          const SizedBox(height: 14),

          // Recent visits
          Text('RECENT VISITS', style: TextStyle(
            fontSize: 11, fontWeight: FontWeight.w700, color: SkiColors.text3,
            letterSpacing: 0.8,
          )),
          const SizedBox(height: 8),
          for (final visit in _recentVisits) ...[
            _VisitRow(visit: visit),
            const SizedBox(height: 5),
          ],
          const SizedBox(height: 16),
        ],
      ),
    );
  }
}

class _PassCard extends StatelessWidget {
  const _PassCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft, end: Alignment.bottomRight,
          colors: [Color(0xFF1E40AF), SkiColors.electric, Color(0xFF60A5FA)],
        ),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(color: SkiColors.electric.withValues(alpha: 0.25), blurRadius: 32, offset: const Offset(0, 8)),
        ],
      ),
      child: Stack(
        children: [
          // Decorative circles
          Positioned(top: -40, right: -30, child: Container(
            width: 140, height: 140, decoration: BoxDecoration(
              shape: BoxShape.circle, color: Colors.white.withValues(alpha: 0.07),
            ),
          )),
          Positioned(bottom: -30, left: -20, child: Container(
            width: 100, height: 100, decoration: BoxDecoration(
              shape: BoxShape.circle, color: Colors.white.withValues(alpha: 0.04),
            ),
          )),

          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('AX 3 DOMAINES', style: TextStyle(
              fontSize: 11, fontWeight: FontWeight.w700,
              color: Colors.white.withValues(alpha: 0.55),
              letterSpacing: 1.5,
            )),
            const SizedBox(height: 12),
            const Text('Season Pass', style: TextStyle(
              fontSize: 24, fontWeight: FontWeight.w900, color: Colors.white,
            )),
            const SizedBox(height: 4),
            Text('Valid: Dec 14, 2025 – Apr 13, 2026', style: TextStyle(
              fontSize: 12, fontWeight: FontWeight.w600,
              color: Colors.white.withValues(alpha: 0.65),
            )),
            const SizedBox(height: 18),

            // Barcode
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.95),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(children: [
                SizedBox(
                  height: 44,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(25, (i) {
                      final rng = math.Random(i * 7);
                      return Container(
                        width: (i % 3 == 0) ? 4 : (i.isOdd ? 2 : 3),
                        height: 36 + rng.nextDouble() * 8,
                        margin: const EdgeInsets.symmetric(horizontal: 1),
                        decoration: BoxDecoration(
                          color: const Color(0xFF1E293B),
                          borderRadius: BorderRadius.circular(1),
                        ),
                      );
                    }),
                  ),
                ),
                const SizedBox(height: 6),
                const Text('AX3D-2026-004182', style: TextStyle(
                  fontSize: 11, fontWeight: FontWeight.w700,
                  color: Color(0xFF1E293B), letterSpacing: 2,
                )),
              ]),
            ),

            const SizedBox(height: 14),
            // Holder
            Row(children: [
              Container(
                width: 34, height: 34,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withValues(alpha: 0.2),
                ),
                child: const Icon(Icons.person, size: 18, color: Colors.white),
              ),
              const SizedBox(width: 10),
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('Alex Street', style: TextStyle(
                  fontSize: 13, fontWeight: FontWeight.w800, color: Colors.white,
                )),
                Text('alex@example.com', style: TextStyle(
                  fontSize: 11, color: Colors.white.withValues(alpha: 0.45),
                )),
              ]),
            ]),
          ]),
        ],
      ),
    );
  }
}

class _Visit {
  const _Visit({required this.date, required this.duration, required this.runs});
  final String date, duration;
  final int runs;
}

const _recentVisits = [
  _Visit(date: 'Mar 18', duration: '5h 12m on mountain', runs: 14),
  _Visit(date: 'Mar 15', duration: '6h 30m on mountain', runs: 18),
  _Visit(date: 'Mar 12', duration: '4h 45m on mountain', runs: 11),
  _Visit(date: 'Mar 8', duration: '7h 02m on mountain', runs: 22),
  _Visit(date: 'Mar 5', duration: '3h 55m on mountain', runs: 9),
];

class _VisitRow extends StatelessWidget {
  const _VisitRow({required this.visit});
  final _Visit visit;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: SkiColors.glassLight,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: SkiColors.glassBorder),
      ),
      child: Row(children: [
        Text(visit.date, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700), textAlign: TextAlign.left),
        const SizedBox(width: 10),
        Expanded(child: Text(visit.duration, style: const TextStyle(fontSize: 12, color: SkiColors.text2))),
        Text('${visit.runs} runs', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: SkiColors.ice)),
      ]),
    );
  }
}
