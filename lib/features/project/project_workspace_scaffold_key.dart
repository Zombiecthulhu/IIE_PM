import 'package:flutter/material.dart';

/// [GlobalKey] for the narrow-layout [Scaffold] on [ProjectPage] so the
/// [InfoBar] can open the project drawer.
final GlobalKey<ScaffoldState> projectWorkspaceScaffoldKey =
    GlobalKey<ScaffoldState>();
