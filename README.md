# <img src="https://raw.githubusercontent.com/Orbitingpoint/OrbitExtraResources/main/icons/icon-192.png" width="40" height="40" alt="OrbitBuilder icon">rbitBuilder

### Latest download can be found [here](https://github.com/Orbitingpoint/OrbitBuilder/releases)

---
## Usage

### Building the game's executable

**1. Select the APK**

Before building, you need to provide the original game APK.

Click the **Browse** button and navigate to the APK you want to use.

**2. Select your mods**

Once the APK has been loaded, you can choose which mods you want to bundle.

Hovering over a mod will display a short description of its functionality.

**3. Configure the required tools**

Press **Build**, you may encounter errors indicating that some required items are missing.

To fix it:

1. Open the **Tools** menu in the top bar.
2. Select **Tool Paths and Build Settings**.
3. Find the missing dependencies and input the path.

For example:

| Setting         | Path                                        |
| --------------- | ------------------------------------------- |
| AIR SDK folder  | `C:\AIRSDK\AIRSDK_51.4.1`                   |
| Java executable | `C:\java\jdk-25.0.1.8-hotspot\bin\java.exe` |
| FFDec.jar       | `C:\downloads\ffdec\ffdec.jar`              |


**4. Install the missing dependencies**

In particular, you may find that the AIR SDK and the ane folder are missing.

&nbsp;&nbsp;<img src="https://raw.githubusercontent.com/Orbitingpoint/OrbitExtraResources/main/icons/icon-48.png" width="10" height="10" alt="icon"> **AIR SDK:** You can download it from the [official AIR SDK documentation](https://airsdk.dev/docs/basics/install/windows).
    
&nbsp;&nbsp;<img src="https://raw.githubusercontent.com/Orbitingpoint/OrbitExtraResources/main/icons/icon-48.png" width="10" height="10" alt="icon"> **ANE files:** Not included in this repository because they contain native libraries used by the game to interact with &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;the device. <br>
&nbsp;&nbsp;&nbsp; A recreation of those can be found in the [OrbitAne repository](https://github.com/Orbitingpoint/OrbitAne).

Download the `out_shim` directory and extract it. Your directory structure should look something like this:

	C:\downloads\out_shim\\out_shim

**5. Verify the configurations**

Once all dependencies have been configured, click **Check Paths** to verify that everything is correctly set up.

If everything is configured correctly, you can proceed with the build.

**6. Locate the output**

Click **Build** to generate your APK.

The resulting file will be placed in the specified output folder.

---
## World Flipper 1.8.1 (GlobalPoint) on Windows

OrbitBuilder can also build version 1.8.1, the game [GlobalPoint](https://github.com/NekoWeeb19/globalpoint) uses. The game is not included: you bring your own APK.

**1. Get what you need**

| What | Where |
| --- | --- |
| OrbitBuilder with 1.8.1 support | [Compile it](#compiling-the-project) from this branch |
| World Flipper APK, **build 25** | [GlobalPoint's downloads](https://github.com/NekoWeeb19/globalpoint/blob/main/docs/INSTALL.md#downloads) |
| AIR SDK | [airsdk.dev](https://airsdk.dev/docs/basics/install/windows) |
| Java, 64-bit | For example [Temurin](https://adoptium.net). Let its installer add Java to `PATH`: the AIR SDK looks for it there |
| ANE files (`out_shim` folder) | [OrbitAne](https://github.com/Orbitingpoint/OrbitAne) |
| Six more ANE files for 1.8.1 | [jistingrid/OrbitBuilder](https://github.com/jistingrid/OrbitBuilder/tree/globalorbit/games/1.8.1/ane) |

FFDec is only needed for the search fix mod. Without it, switch that mod off.

**2. Add the six ANE files**

Put them in `games\1.8.1\ane`, next to `OrbitBuilder.exe`.

**3. Set the tool paths**

Open **Tools > Tool paths and build settings** and fill in **AIR SDK folder**, **Java executable**, the ANE folder (`out_shim`) and **FFDec.jar** ([FFDec](https://github.com/jindrapetrik/jpexs-decompiler/releases)). Press **Check paths**.

**4. Choose the APK**

Press **Browse** and pick the build 25 APK. OrbitBuilder recognises 1.8.1 by itself and shows the mods made for it. Leave **PC window and F1 menu** on if you want to resize the window and use the in-game PC options, and **Search and text boxes for PC** on for working searches. That one adds about a minute to the build.

**5. Build**

Press **Build Windows (.exe)**. The game is put in `out\cn-<date>\WorldFlipperPC`, inside OrbitBuilder's folder unless you changed the output folder.

**6. Set up the server and the game files**

The game needs a GlobalPoint server and about 10.5 GB of game files before it can start. The [GlobalPoint companion for Windows](https://github.com/jistingrid/globalpoint-companion-pc) sets up both.

### Window and keys

Drag the window's edges to resize it, or maximize it. The game keeps its shape, and the window opens at the size you last used. Small windows are drawn smoothly; **Smooth Picture** in the F1 menu switches between 4x, 2x and 1x (off). The **Sharp pictures with Smooth Picture** mod keeps unit art and effects sharp in small windows too.

The **Search and text boxes for PC** mod makes searches ignore capital letters and spaces, and lets OK be clicked while typing.

**F1** opens the PC options: volume, always on top, keep playing when the window loses focus, smooth picture, and the keys.

| Action | Key |
| --- | --- |
| Flip and dash | Left / Right |
| Flip only | Space |
| Skills | 1, 2, 3 |
| Auto mode / auto skill | A / S |
| Pause, back | Esc |

---
## Compiling the Project

### Requirements

[Haxe](https://haxe.org) "Preferably, the latest version of Haxe."

and the following haxe libs:

&nbsp;&nbsp;<img src="https://raw.githubusercontent.com/Orbitingpoint/OrbitExtraResources/main/icons/icon-48.png" width="10" height="10" alt="icon"> [haxeui-core](https://github.com/haxeui/haxeui-core)<br>

&nbsp;&nbsp;<img src="https://raw.githubusercontent.com/Orbitingpoint/OrbitExtraResources/main/icons/icon-48.png" width="10" height="10" alt="icon"> [haxeui-hxwidgets](https://github.com/haxeui/hxwidgets)

All of which can be installed with the following command:

	haxelib install haxeui-core 1.7.0
	haxelib install haxeui-hxwidgets 1.7.0

Once you have all the requirements you can build the project with

	haxe build.hxml

Once the build process is complete, depending on your operating system, you may need to install additional dependencies before running the compiled application,

#### If you are on windows:
you will need to supply the DLLs required by hxWidgets in order to run, to do so follow [this guide](https://haxeui.org/getting-started/haxeui-hxwidgets/)

#### Linux:
Run the following command:

	apt-get install libwxgtk3.0-dev libwxbase3.0-dev libwxgtk-webview3.0-dev

#### OSX:

	brew update
	brew install wxwidgets
