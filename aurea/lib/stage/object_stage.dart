import 'package:flutter/widgets.dart';

import 'object_stage_controller.dart';

/// 灵物舞台 Widget。内部可以是 3D 视图，也可以是视频 + 特效层。
abstract class ObjectStage extends StatelessWidget {
  const ObjectStage({super.key, required this.controller});

  final ObjectStageController controller;
}
