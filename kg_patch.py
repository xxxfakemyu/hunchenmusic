import pathlib, re, os

def rd(p): return pathlib.Path(p).read_text()
def wr(p, s): pathlib.Path(p).write_text(s)

# 显示名 + 包名 + 部署版本 + Pod 版本
ip = 'kgapp/ios/Runner/Info.plist'
wr(ip, rd(ip).replace('<string>KA Music</string>', '<string>HunChen</string>'))
pb = rd('kgapp/ios/Runner.xcodeproj/project.pbxproj')
pb = re.sub(r'PRODUCT_BUNDLE_IDENTIFIER = [^;]+;', 'PRODUCT_BUNDLE_IDENTIFIER = app.HunChen.hc2;', pb)
pb = re.sub(r'IPHONEOS_DEPLOYMENT_TARGET = [^;]+;', 'IPHONEOS_DEPLOYMENT_TARGET = 15.0;', pb)
wr('kgapp/ios/Runner.xcodeproj/project.pbxproj', pb)
pf = rd('kgapp/ios/Podfile')
pf = pf.replace("platform :ios, '13.0'", "platform :ios, '15.0'")
pf = pf.replace("= '13.0'", "= '15.0'")
wr('kgapp/ios/Podfile', pf)
c = 'kgapp/lib/config/app_config.dart'
if os.path.exists(c): wr(c, rd(c).replace("appName = 'KA Music'", "appName = 'HunChen'"))

# Dock 贴地：去掉底部留白，只留上圆角
p = 'kgapp/lib/ui/pages/app_shell.dart'
src = rd(p); i = src.find('class _LiquidGlassBottomBar')
if i > 0:
    head, tail = src[:i], src[i:]
    tail = tail.replace("""          28,
          0,
          28,
          bottomInset > 0 ? bottomInset : 14,""", """          0,
          0,
          0,
          0,""")
    tail = tail.replace("constraints: const BoxConstraints(maxWidth: 360),", "constraints: const BoxConstraints(),")
    tail = tail.replace("borderRadius: BorderRadius.circular(100)",
        "borderRadius: const BorderRadius.only(topLeft: Radius.circular(18), topRight: Radius.circular(18))")
    wr(p, head + tail); print('dock patched')
