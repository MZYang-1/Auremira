import 'package:flutter/foundation.dart';

import 'object_state.dart';

/// 灵物舞台控制器。
///
/// 轨 1（真 3D）与轨 2（视频）各提供一个实现，W4 定案后删掉另一个，
/// **业务代码一行不用改**。
///
/// 相对 M0 交接单的补充：`pause` / `resume` / `setRenderTier` / `dispose`
/// （前端详细设计附录 A）。
abstract class ObjectStageController extends ChangeNotifier {
  ObjectState get state;

  /// 切换灵物。seed 决定色调与结构变体。
  Future<void> setObject(String objectId, {required int seed});

  /// 用户开始长按
  void beginCharge();

  /// 长按过程中持续回调，value 为 0.0–1.0
  void updateCharge(double value);

  /// 蓄力完成（value 达到 1.0）后调用：dormant → lit
  Future<void> completeCharge();

  /// 用户中途松手：回退到 dormant
  Future<void> cancelCharge();

  /// 播放抽牌瞬间的绽放效果：lit → blooming → revealed
  Future<void> playBloom();

  /// 回到休眠态（次日重置用）
  Future<void> reset();

  /// 截取当前画面，用于生成分享卡片。目标 2160×3840。
  /// 轨 2（视频）需要能截取当前视频帧。
  Future<Uint8List> captureSnapshot({int width = 2160, int height = 3840});

  /// App 进入后台：停止渲染循环以省电
  void pause();

  /// App 回到前台
  void resume();

  /// 画质降级/升级（设备分级、低电量、热状态）
  void setRenderTier(RenderTier tier);

  /// 同步系统"减弱动效"设置
  void setReduceMotion(bool value);
}
