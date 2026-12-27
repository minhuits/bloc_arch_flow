// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'src/track_a_counter.dart';
import 'src/track_b_catalog.dart';

void main() => runApp(const BlocArchFlowExampleApp());

class BlocArchFlowExampleApp extends StatelessWidget {
  const BlocArchFlowExampleApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'bloc_arch_flow v2.0',
      theme: ThemeData(colorSchemeSeed: Colors.indigo, useMaterial3: true),
      home: DefaultTabController(
        length: 2,
        child: Scaffold(
          appBar: AppBar(
            title: const Text('bloc_arch_flow v2.0'),
            bottom: const TabBar(
              tabs: [
                Tab(text: 'Track A: Cubit'),
                Tab(text: 'Track B: FlowBloc'),
              ],
            ),
          ),
          body: const TabBarView(
            children: [TrackACounterTab(), TrackBCatalogTab()],
          ),
        ),
      ),
    );
  }
}
