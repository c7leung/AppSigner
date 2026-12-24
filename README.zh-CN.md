# AppSigner

[English](README.md)

一个小巧的 macOS 应用，用来清除你所选应用的隔离属性（quarantine），并对其进行临时签名（ad-hoc signing）。

## 功能

打开 AppSigner，输入或粘贴应用名称，例如 `fm.app`，或者点击 **Choose App…**，从 `/Applications` 里选择一个应用。然后点击 **Sign**，或按 Return。

AppSigner 会在后台运行下面两条命令，不会打开终端：

```sh
xattr -cr /Applications/fm.app
codesign --force --deep --sign - /Applications/fm.app
```

两条命令都成功后，窗口会显示绿色的成功提示。如果失败，则会显示错误信息。

只输入应用名称时，会当作 `/Applications` 里的应用。如果该应用属于系统或其他用户，macOS 可能会要求输入管理员密码。

应用界面目前是英文。

## 系统要求

- macOS 11 或更高版本
- 从源码构建需要 Xcode Command Line Tools（`xcode-select --install`）

附带的构建脚本面向 Apple 芯片（`arm64`）。

## 构建

```sh
./build.sh
```

这会生成 `AppSigner.app`。如果需要，可以把它复制到 `/Applications`：

```sh
cp -R AppSigner.app /Applications/
```

## 注意

清除隔离属性并替换应用签名，会改变 macOS 对待该应用的方式。请只对你信任的应用这样做。

## 许可证

MIT
