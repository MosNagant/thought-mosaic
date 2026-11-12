import SwiftUI
import AppIntents

struct ShortcutGuideView: View {
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        NavigationStack {
                List {
                    Section("桌面组件") { Text("长按 iPhone 桌面，添加 Thought Mosaic 小组件。点击“拍照记录”即可打开相机。") }
                    Section("截图分享 · A1") {
                        Text("完成系统截图 → 打开截图预览 → 分享 → Thought Mosaic。在分享面板内写想法、加标签并保存；下次打开 App 会自动导入。若首次找不到，请在分享列表的“更多”中启用 Thought Mosaic。")
                        Text("也可以在 App 中点击“导入截图”，从相册选择。系统截图浮窗不会增加自定义按钮；原型中的浮窗可在“快捷唤醒体验”中演示。")
                    }
                    Section("轻点背面 · B") {
                        BackTapSetupInstructions()
                    }
                    Section("其他快捷入口") {
                        Text("也可以创建“拍照记录”或“导入截图”快捷指令。支持操作按钮的机型可在设置中绑定快捷指令。")
                        Text("若快捷动作尚未索引，可使用“URL”与“打开 URL”两步，分别填写 thoughtmosaic://direct、thoughtmosaic://camera 或 thoughtmosaic://screenshot。")
                    }
                    Section("与原型的区别") {
                        Text("B 方案已改为 iOS 支持的轻点背面两下。普通 App 无法注册跨 App 的两指或三指上滑唤醒手势。")
                    }
                }.navigationTitle("快捷入口").navigationBarTitleDisplayMode(.inline)
                    .toolbar { ToolbarItem(placement: .confirmationAction) { Button("完成") { dismiss() } } }
        }
    }
}
