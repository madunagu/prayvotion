import 'package:flutter/material.dart';

class MinistersScreen extends StatelessWidget {
  const MinistersScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Ministers')),
      body: const Center(child: Text('Ministers, worship leaders and singers')),
    );
  }
}
