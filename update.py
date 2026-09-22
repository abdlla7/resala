import os
path = r'pubspec.yaml'
with open(path, 'r', encoding='utf-8') as f:
    content = f.read()

target = 'min_sdk_android: 21'
replacement = target + '\n  adaptive_icon_background: "#FFFFFF"\n  adaptive_icon_foreground: "images/app_icon.jpg"'

if target in content and 'adaptive_icon_background' not in content:
    with open(path, 'w', encoding='utf-8') as f:
        f.write(content.replace(target, replacement))
        print('Updated pubspec.yaml')
