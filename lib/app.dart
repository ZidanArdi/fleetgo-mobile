import 'package:flutter/material.dart';

class FleetGoApp extends StatelessWidget {
  const FleetGoApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'FleetGo',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.blue),
        useMaterial3: true,
      ),
      home: const _FleetGoBootstrapScreen(),
    );
  }
}

class _FleetGoBootstrapScreen extends StatelessWidget {
  const _FleetGoBootstrapScreen();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'FleetGo',
              style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold),
            ),
            SizedBox(height: 8),
            Text('Fleet & Logistics Management System'),
          ],
        ),
      ),
    );
  }
}
