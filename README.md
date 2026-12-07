<p align="center">
  <img src="docs/assets/icon.png" width="120" alt="应用图标">
</p>

<h1 align="center">昏沉音乐</h1>

<p align="center">把几家的曲库收进一个 App，iPhone、iPad、Mac 共用一套原生界面。</p>

<p align="center">iOS / iPadOS 16+ · macOS 15+ · SwiftUI</p>

---

## 这是做什么的

网易云音乐、QQ 音乐、酷狗音乐、汽水音乐，四个平台的账号在同一个侧边栏里排开：
扫码或导入凭证登录，点头像切换，歌单、收藏、每日推荐、排行榜都在同一个界面里出现，
不用在四个 App 之间来回跳。

页面是原生 SwiftUI 画的，不是套壳网页；iPhone、iPad、Mac 各自有布局，
同一首歌在三块屏幕上都能接着放。

## 主要能力

- **一个入口管四个平台**：账号并排、在线状态与会员身份可见，登录数据可导出到剪贴板再导入。
- **统一的曲库体验**：搜索、专辑、歌单、收藏、每日推荐、排行榜，跨平台结果混排。
- **歌词**：逐字高亮、滚动跟随、手动偏移、多来源切换；网易云 / QQ / 酷狗可按歌曲 ID 直配歌词。
- **播放**：迷你播放条、全屏详情、待播清单、倍速、循环、后台播放与锁屏控制。
- **灰色歌曲换源**：某个平台只给试听片段时自动切到可用音源，都失败才提示原因。
- **三端一致的细节**：卡片、行高、圆角、动效在各端对齐，深浅色跟随系统。

## 目录结构

```
Sources/Coda/         核心：播放、歌词、各平台 API、设计系统
Sources/iOS&iPadOS/   iOS / iPadOS 外壳与配置
Sources/MacOS/        macOS 入口
ios/                  XcodeGen 工程描述（project.yml）
Config/               包标识与品牌配置
docs/                 架构说明、截图、发布文档
ThirdPartyNotices/    第三方组件与参考项目声明
```

## 从源码构建

需要 macOS 15+ 与 Xcode 16+。

```bash
# 只编核心包
swift build

# 生成 iOS 工程并编译
cd ios && xcodegen generate
xcodebuild -project CodaIOS.xcodeproj -scheme CodaIOS \
  -sdk iphoneos -configuration Release CODE_SIGNING_ALLOWED=NO
```

包标识与显示名在 `Config/AppIdentity.xcconfig` 里改，默认 `app.HunChen.ccc`。
打出来的包是未签名的，需要自己用全能签、AltStore 或 SideStore 重签安装。

仓库里的 workflow 只负责编译与打包，不涉及签名证书；想直接出 ipa 可以走 `unsigned-ipa` 那条流程。

## 许可

本项目以 **AGPL-3.0-or-later** 发布，完整条款见 `LICENSE` 与 `COPYING`。

界面与部分模块改编自公开的开源实现，原始版权与许可声明保留在对应源文件头、
`LICENSE`、`COPYING` 与 `ThirdPartyNotices/` 中；再分发时请一并保留这些文件。

## 致谢

歌词解析、各平台接口、图标与流式播放等能力分别来自不同的开源项目，
各自的作用与授权写在 `ThirdPartyNotices/` 目录里。
