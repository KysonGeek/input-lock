# 输入法锁

macOS 菜单栏工具，适用于 macOS 11 或更高版本，支持 Apple 芯片和 Intel Mac。

## 从源码运行

1. 解压源码包，把 `input-lock` 文件夹放在「下载」目录。
2. 打开「终端」。首次在这台 Mac 上编译程序时，运行 `xcode-select --install` 并按提示完成安装。如果系统提示命令行工具已安装，直接继续。
3. 在终端执行以下命令。

   ```sh
   cd ~/Downloads/input-lock
   sh build.sh && open "build/输入法锁.app"
   ```

4. 点击屏幕顶部菜单栏的开锁图标，选择「锁定当前输入法」，或直接选择要固定的输入法。需要恢复自由切换时，点「解除锁定」。

以后双击 `build` 文件夹中的「输入法锁.app」即可启动，也可以退出后把它拖到「应用程序」中使用。
# input-lock
