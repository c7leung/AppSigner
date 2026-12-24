# AppSigner

中文说明：[README.zh-CN.md](README.zh-CN.md)


A small macOS app that clears quarantine attributes and ad-hoc signs an application you choose.

## What it does

Open AppSigner, type or paste an app name such as `fm.app`, or click **Choose App…** and pick one from `/Applications`. Then click **Sign**, or press Return.

AppSigner runs these two commands in the background, without opening Terminal:

```sh
xattr -cr /Applications/fm.app
codesign --force --deep --sign - /Applications/fm.app
```

When both succeed, the window shows a green success message. If something fails, it shows the error instead.

A bare name is treated as an app in `/Applications`. If the app is owned by the system or another user, macOS may ask for an administrator password.

## Requirements

- macOS 11 or later
- Xcode Command Line Tools, to build from source (`xcode-select --install`)

The included build script targets Apple silicon (`arm64`).

## Build

```sh
./build.sh
```

This produces `AppSigner.app`. Copy it to `/Applications` if you like:

```sh
cp -R AppSigner.app /Applications/
```

## Note

Clearing quarantine and replacing an app's signature changes how macOS treats that app. Only do this for apps you trust.

## Licence

MIT
