# PiliNara fork 开发约定

## 按任务读取

- 接续 iOS 分支工作时，先看[当前进度](docs/ios-fork-status.md)的待办，再打开对应源码或测试。其他任务直接定位相关目录。避免遍历仓库、SDK、依赖缓存和旧日志。
- 下滑动画从 `lib/features/player_navigation/player_swipe_back.dart` 入手。手势识别在 `lib/plugin/pl_player/view/view.dart`，视频和直播的页面接入分别在 `lib/pages/video/view.dart`、`lib/pages/live_room/view.dart`。
- 播放设置入口是 `lib/pages/setting/models/play_settings.dart`，持久化键及默认值见 `lib/utils/storage_key.dart` 和 `lib/utils/storage_pref.dart`。
- 小窗生命周期先查[现有实现说明](docs/inapp_pip_implementation.md)。视频和直播分别由 `lib/services/pip_overlay_service.dart` 和 `lib/services/live_pip_overlay_service.dart` 接管。

## 分支约束

- 下滑返回仅在 iOS 提供，默认关闭。每次返回一层（全屏 → 详情页 → 上一页），沿用现有小窗设置和播放控制器。手势变化尽量集中在独立模块，保持上游页面接入点精简。
- 手势改动运行 `flutter test test/features/player_swipe_back_test.dart`。本 fork 的构建交付仅需 IPA，使用[专用工作流](.github/workflows/ios-swipe-back.yml)。

## 阶段收尾

每完成一个阶段，只更新[当前进度](docs/ios-fork-status.md)中变化的结论、证据和下一步。用新验证结果替换旧状态，移除已完成的待办。长期入口或约束发生变化时才更新本文件。详细日志保留在原处。
