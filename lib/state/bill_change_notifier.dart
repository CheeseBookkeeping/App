import 'package:flutter/foundation.dart';

/// 账单变更广播 —— 全局单例
///
/// **要解决的问题**：`MainShell` 用 `IndexedStack` 保活三个子页，
/// 「明细 / 统计 / 我的」各自持有一份数据副本，且只在 `initState` 拉取一次。
/// 记完一笔后切到统计页，看到的是记之前的数据，必须手动下拉才更新。
///
/// **做法**：任何写操作（新增 / 编辑 / 删除）完成后调用 [notifyChanged]，
/// 所有订阅页收到通知后各自重新查询。读操作之间互不感知，各页只关心自己的视图。
///
/// 不使用第三方状态管理框架（需求基线 D-02），只用 Flutter 自带的 [ChangeNotifier]。
class BillChangeNotifier extends ChangeNotifier {
  BillChangeNotifier._();

  /// 全局唯一实例
  static final BillChangeNotifier instance = BillChangeNotifier._();

  /// 通知所有订阅页重新加载账单数据。
  ///
  /// 页面在自己的 `initState` 中 `addListener(回调)`，在 `dispose` 中移除。
  void notifyChanged() => notifyListeners();
}
