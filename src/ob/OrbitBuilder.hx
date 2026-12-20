package ob;

import haxe.ui.HaxeUIApp;

class OrbitBuilder {
	static function main():Void {
		var appDir = Util.baseDir();
		Util.mkdirs(ModStore.dir(appDir));

		var args = Sys.args();
		if (args.length > 0) Sys.exit(commandLine(appDir, args));

		try {
			Native.hideConsole();
			var app = new HaxeUIApp();
			app.ready(function() {
				app.icon = "icon.ico";
				app.addComponent(new MainView());
				app.start();
			});
		} catch (e:Dynamic) {
			Sys.println("FAILED: " + Util.describe(e));
			Sys.exit(1);
		}
	}

	/** `OrbitBuilder.exe --build <apk or swf>` builds with the saved settings and mods, without the window. */
	static function commandLine(appDir:String, args:Array<String>):Int {
		if (args.length != 2 || args[0] != "--build") {
			Sys.println("Usage: OrbitBuilder.exe --build <apk or swf>");
			return 2;
		}
		var log = function(line:String) Sys.println(line);
		try {
			var target = Patcher.detect(appDir, args[1]);
			ModStore.extractDefaults(appDir, log);
			PcBuild.run(args[1], ModStore.loadFor(appDir, target.game, log), target, ObSettings.load(appDir), log);
			return 0;
		} catch (e:Dynamic) {
			log("FAILED: " + Util.describe(e));
			return 1;
		}
	}
}
