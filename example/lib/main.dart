import 'package:material_ui/material_ui.dart';
import 'package:mjux/mjux.dart';

void main() => runApp(
  const MaterialApp(
    debugShowCheckedModeBanner: false,
    home: PanelScaffold(
      title: 'MJUX',
      body: Center(child: Text('Hello, World!')),
    ),
  ),
);
