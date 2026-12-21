# Seven JV iOS 版

SwiftUI iOS 版，零第三方依赖，最低 iOS 16。桌面名/关于页等用户可见名称为
**Seven JV**（内部工程/target 名仍为 SevenTV，Bundle ID 不变）。

- Bundle ID：`com.jjking466.seventv`
- 版本：2.0.0 (200)
- 工程生成：XcodeGen（`project.yml`）
- 三站：123AV / HoHoJ / HelloAVGirls（MissAV 已删除，勿加回）
- 四分类：有码 / 无码 / 素人 / 中字

## 界面设计（极简黑定稿）

- **纯黑背景、白字、单列大卡片**：16:9 封面大图（左下播放圈、右下时长徽标），
  标题与站名/番号在封面下方，不压图、无玻璃、无取色辉光、无自定义壁纸。
- **无底部导航栏**：导航走左侧侧边栏（顶部菜单按钮打开，含首页/收藏/我的与
  主题色快捷切换），首页顶部另有收藏/我的入口图标。
- **主题色可自定义**：纯白（默认）/粉/紫/蓝/青/绿/橙/红 8 色，在「我的 →
  主题色」或侧边栏底部选择并持久化；按钮、站点/分类选中态、侧边栏选中、
  播放按钮、收藏爱心、开关等强调元素随主题色（亮色主题按钮用黑字）。
- **顶部搜索条常驻**：深灰胶囊搜索框，番号/关键词回车搜索，清除恢复分类列表。
- **分类文字页签**：有码/无码/素人/中字，选中白字加粗 + 主题色下划线滑动；
  站点切换选中为主题色胶囊。
- **详情页**：纯黑，16:9 封面/播放器（点播放原位变播放器）、主题色播放按钮、
  深灰操作按钮（原站页选中态主题色）、信息深灰卡；夜间影院模式保留
  （全黑、播放器居中、自动压低亮度，可在「我的」设为默认）。
- 加载骨架为深灰占位；封面带 Referer 加载防 403。

## 功能

| 功能 | 说明 |
|---|---|
| 三站四分类列表 | 123AV `/cn/censored`·`/cn/uncensored`·`/cn/genres/amateur`·中字搜索；HoHoJ `/search?type=censored/uncensored/chinese`·素人搜索；HelloAVGirls 官方 API labels 8/9/17·素人 word 搜索，每页 30 |
| 搜索 | 三站各自搜索接口，分页上一页/下一页 |
| 源1直取播放 | 123AV 详情 embed → `GET {embed}/stream?id=` 取 m3u8，播放带 embed 域名 Referer；HoHoJ 详情 iframe `/embed` 提取 m3u8（文件名含空格自动编码）；HelloAVGirls 拼流 `base_link+id+video_options[0]`，流域名 v1~v6 探测。AVPlayer 播放，带 Referer/UA 过防盗链，支持全屏/画中画 |
| 重新取源 | 每次新鲜解析 m3u8，不复用过期 token |
| 原站页兜底 | 直取失败可切原站详情页/embed HTML |
| 收藏 | 本地持久化（UserDefaults JSON），长按删除、清空 |
| 主题色 | 8 色可选，持久化到本机 |
| 年龄确认+免责+隐私 | 首次启动确认门，「我的」可查看/重置 |
| 运行日志 | 请求/取流诊断，可复制回传 |

## 构建

本地（需 macOS + Xcode）：

```bash
brew install xcodegen
xcodegen generate
open SevenTV.xcodeproj
```

CI：`.github/workflows/build-ios.yml`（macos-26-intel runner，XcodeGen 生成工程，
未签名构建打 IPA，上传 artifact `SevenTV-unsigned-ipa`；打 `ios-v*` 标签时发 Release）。
**只写了工作流文件，尚未建 GitHub 仓库、未推送、未发 Release，等用户确认。**

未签名 IPA 用 AltStore / SideStore 自签（免费 Apple ID 7 天续签）。
iPhone 测站点建议开代理/VPN（与安卓真机环境一致）。

## 已知限制（未编译验证）

- 本机无 Xcode/Swift，**源码未经编译验证、未真机验证**，
  首次 CI 构建可能报语法/API 错误，需按日志修。
- 列表/详情为正则解析（按安卓实测 DOM 特征），站点改版或 Cloudflare 验证时
  可能解析为空，此时走原站页兜底；总页数官网未给统一接口，只显示「第 X 页」。
- AppIcon 只有占位 Contents.json，无图标图片，构建会警告、桌面图标为空。

## 目录

```
project.yml                  XcodeGen 工程定义（桌面名 Seven JV）
.github/workflows/           CI 未签名 IPA（macos-26-intel）
SevenTV/                     内部工程目录（名称不变）
  SevenTVApp.swift           入口（全局主题色 tint）
  Core/                      模型/站点URL/HTML工具/网络/三站解析与取流/收藏/设置（含主题色）/日志
  Views/                     年龄门+侧边栏/极简黑单列大卡片首页/详情+影院模式/
                             收藏/我的（主题色选择）/播放器/原站页/极简黑基础件与封面加载
```
