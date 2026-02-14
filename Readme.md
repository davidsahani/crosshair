# Crosshair: A Customizable Screen Crosshair Overlay for Windows

Crosshair is a lightweight Windows application that renders a fully customizable crosshair overlay on your screen. It consists of two components: a **C++ overlay renderer** that draws the crosshair using GDI+, and a **Flutter settings app** that provides an intuitive GUI to configure crosshair properties in real time via IPC.

## Key Features

1. **Custom Crosshair Image**: Load any PNG image as your crosshair overlay, or use the included default crosshair crosshairs.

2. **Real-Time Customization**: Adjust size, color, and position instantly through the Flutter settings app — changes are reflected on screen immediately via Win32 message-based IPC.

3. **Precise Positioning**: Place your crosshair at exact screen coordinates using manual input fields or an interactive position picker with a live minimap grid.

4. **Color Tinting**: Apply any color tint to your crosshair with a built-in color picker, including support for transparency.

5. **Resource Efficient**: The crosshair process is automatically suspended when idle and resumed on-demand, minimizing CPU and memory usage when settings aren't being adjusted.

6. **Process Management**: Start and stop the crosshair overlay directly from the settings app — no need to manage processes manually.

## Building Crosshair

Follow these steps to successfully build Crosshair on your system.

### 1. Install Prerequisites

**For the C++ crosshair overlay:**

1. **[Visual Studio Community 2022](https://visualstudio.microsoft.com/thank-you-downloading-visual-studio/?sku=Community&rel=17)** *or* **[Visual Studio Build Tools](https://visualstudio.microsoft.com/visual-cpp-build-tools/)**
2. **Desktop Development with C++** workload (install via the Visual Studio Installer).
3. **Windows 11 SDK** (version 10.0.22621.0 or later), available through the Visual Studio Installer.

**For the Flutter settings app:**

Install Flutter by following the instructions in [Getting started with Flutter](https://docs.flutter.dev/get-started/install).

### 2. Verify Flutter Installation

- Ensure Flutter is added to your system's PATH environment variable.
- Run `flutter doctor` in the command line to verify there are no issues.

### 3. Build the C++ Overlay

1. Open the project in VS Code.
2. Install the [CMake Tools extension](https://marketplace.visualstudio.com/items?itemName=ms-vscode.cmake-tools).
3. Open the command palette (`Ctrl+Shift+P`) and run **CMake: Configure**.
4. After configuration completes, run **CMake: Build**.

### 4. Build the Flutter Settings App

1. Open a terminal and navigate to the `settings` directory.
2. Run the following commands:

```bash
flutter pub get
flutter build windows
```

### 5. Install (Optional)

1. Download [Inno Setup](https://jrsoftware.org/isinfo.php) and install it (default path: `C:\Program Files (x86)`).
2. Open `setup.iss` with Inno Setup and compile it to generate the installer.

## Troubleshooting

* **Missing Dependencies:**
  Double-check that the required Visual Studio workload and Windows SDK are installed.

* **Build Errors Related to CMake:**
  Ensure CMake is properly detected by VS Code. Try reloading the window or verifying your extension and kit configuration.

* **Flutter Build Issues:**
  Run `flutter doctor` to diagnose missing dependencies. Ensure the `win32` and `ffi` packages resolve correctly with `flutter pub get`.
