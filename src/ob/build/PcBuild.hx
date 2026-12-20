package ob.build;

import sys.FileSystem;
import haxe.io.Bytes;
import haxe.io.Path;
import haxe.zip.Uncompress;

/** Windows (AIR bundle) build. */
class PcBuild {
	/** The descriptor and extension folders to use: the game's own pack first, then the settings. */
	static function descriptorFor(target:PatchTarget, s:ObSettings):String {
		return target.packDir.length == 0 ? s.appDesc : Util.join([target.packDir, "application-win.xml"]);
	}

	static function aneDirsFor(target:PatchTarget, s:ObSettings):Array<String> {
		return target.packDir.length == 0 ? [s.aneDir] : [Util.join([target.packDir, "ane"]), s.aneDir];
	}

	public static function checkPrereqs(target:PatchTarget, s:ObSettings, log:String->Void):Void {
		var adt = Util.join([s.airSdk, "bin", "adt.bat"]);
		if (!FileSystem.exists(adt)) throw 'AIR SDK adt.bat not found: $adt (Tools > Tool paths and build settings).';
		var anes = FileSystem.exists(s.aneDir) && FileSystem.isDirectory(s.aneDir)
			? Util.filesWithExt(s.aneDir, ".ane")
			: [];
		if (anes.length < 15) throw 'Need 15 Windows .ane files in AneDir, found ${anes.length} in ${s.aneDir} (Tools > Tool paths and build settings).';
		if (!FileSystem.exists(s.certP12)) throw 'Signing cert not found: ${s.certP12} (Tools > Tool paths and build settings).';
		var appDesc = descriptorFor(target, s);
		if (!FileSystem.exists(appDesc)) throw 'App descriptor not found: $appDesc'
			+ (target.packDir.length == 0 ? ' (Tools > Tool paths and build settings).' : '.');
		log('Prereqs OK: adt + ${anes.length} ANEs + cert + descriptor.');
	}

	static function prepareExtDir(aneDirs:Array<String>, appDesc:String, job:String, log:String->Void):String {
		// Copy only the ANEs listed in the app descriptor
		var ids = new Map<String, Bool>();
		var re = new EReg("<extensionID>([^<]+)</extensionID>", "");
		var xml = Util.readText(appDesc);
		while (re.match(xml)) {
			ids.set(StringTools.trim(re.matched(1)), true);
			xml = re.matchedRight();
		}
		var ext = Util.join([job, "extdir"]);
		Util.mkdirs(ext);
		var n = 0;
		for (id in ids.keys()) {
			var src:String = null;
			for (d in aneDirs) {
				var p = Util.join([d, id + ".ane"]);
				if (src == null && FileSystem.exists(p)) src = p;
			}
			if (src == null) throw 'Missing ANE for $id (looked in ${aneDirs.join(", ")}).';
			Util.copyFile(src, Util.join([ext, id + ".ane"]));
			n++;
		}
		log('Staged $n descriptor-listed ANEs.');
		return ext;
	}

	/** The newest finished build of a game in the output folder, or null. */
	public static function latest(outDir:String, jobPrefix:String):Null<String> {
		if (outDir.length == 0 || !FileSystem.exists(outDir) || !FileSystem.isDirectory(outDir)) return null;
		var jobs = [for (n in FileSystem.readDirectory(outDir)) if (StringTools.startsWith(n, jobPrefix)) n];
		jobs.sort(Reflect.compare);
		jobs.reverse();
		for (n in jobs) {
			var exe = Util.join([outDir, n, "WorldFlipperPC", "WorldFlipper.exe"]);
			if (FileSystem.exists(exe)) return exe;
		}
		return null;
	}

	/**
	 * Builds from an extracted SWF or an Android APK. The log is also written to
	 * build.log in the build's own folder.
	 */
	public static function run(input:String, mods:Array<Mod>, target:PatchTarget,
			s:ObSettings, log:String->Void):String {
		checkPrereqs(target, s, log);
		var enabled = CodePatcher.select(mods, s, log);
		var job = Util.join([s.outDir, target.jobPrefix + Util.stamp()]);
		Util.mkdirs(job);
		var file = sys.io.File.write(Util.join([job, "build.log"]));
		var both = function(line:String) {
			log(line);
			file.writeString(line + "\r\n");
			file.flush();
		};
		try {
			var exe = build(input, mods, enabled, target, s, job, both);
			file.close();
			return exe;
		} catch (e:Dynamic) {
			file.writeString("FAILED: " + Util.describe(e) + "\r\n");
			file.close();
			throw e;
		}
	}

	static function build(input:String, mods:Array<Mod>, enabled:Array<Mod>, target:PatchTarget,
			s:ObSettings, job:String, log:String->Void):String {
		var started = Sys.time();
		log("Building " + target.title + ".");
		var stage = Util.join([job, "app"]);
		Util.mkdirs(stage);
		var files = GameAssets.load(input, target, log);
		var swf = files.swf;
		if (!files.fromApk) log('Source SWF: ${swf.length} bytes, sha256 ${Patcher.sha256(swf).substr(0, 16)}...');
		SwfCheck.check(swf, target, log);
		if (target.cn) swf = CnPatch.apply(swf, target, log);
		else if (s.deobfuscate) swf = Deobfuscator.run(swf, target, Util.join([job, "deobf-names.tsv"]), log);
		else log("Deobfuscation disabled in settings; identifiers stay obfuscated.");
		swf = CodePatcher.apply(swf, enabled, s, Util.join([job, "codework"]), log);
		Util.writeBytes(Util.join([stage, "worldflipper_android_release.swf"]), swf);
		for (name in target.companions) Util.writeBytes(Util.join([stage, name]), files.assets.get(name));
		var desc = Util.join([stage, "application-win.xml"]);
		Util.copyFile(descriptorFor(target, s), desc);
		var liveResize = false;
		for (m in mods) {
			if (ModConfig.isEnabled(m) && (m.platform == "all" || m.platform == "pc")
				&& StringTools.startsWith(m.id.toLowerCase(), "live-resize")) liveResize = true;
		}
		Descriptor.setWindowSize(desc, s, log, liveResize);
		if (liveResize) log("Live resize/maximize enabled (live-resize mod).");
		if (!FileSystem.exists(s.iconsDir)) throw 'Icons folder not found: ${s.iconsDir}';
		Util.copyDir(s.iconsDir, Util.join([stage, "icons"]));
		var extdir = prepareExtDir(aneDirsFor(target, s), Util.join([stage, "application-win.xml"]), job, log);
		var adt = Util.join([s.airSdk, "bin", "adt.bat"]);
		var bundle = Util.join([job, "WorldFlipperPC"]);
		Proc.run(adt, [
			"-package", "-storetype", "pkcs12", "-keystore", s.certP12, "-storepass", s.certPass,
			"-target", "bundle", bundle, Util.join([stage, "application-win.xml"]),
			"-C", stage, "worldflipper_android_release.swf", "icons"
		].concat(target.companions).concat(["-extdir", extdir]), job, log);
		var exe = Util.join([bundle, "WorldFlipper.exe"]);
		if (!FileSystem.exists(exe)) throw "ADT finished but WorldFlipper.exe is missing.";
		if (!target.cn) writeShimServer(bundle, mods, log);
		if (!s.keepWorkFiles) removeWorkFiles([stage, extdir, Util.join([job, "codework"])], log);
		log('WINDOWS BUILD OK in ${Util.elapsed(started)}: $exe');
		return exe;
	}

	/** Deletes this build's own work folders; a leftover file never fails the build. */
	static function removeWorkFiles(dirs:Array<String>, log:String->Void):Void {
		try {
			for (d in dirs) Util.removeTree(d);
			log("Work files removed (Tools > Keep work files keeps them).");
		} catch (e:Dynamic) {
			log("Could not remove every work file: " + Util.describe(e));
		}
	}

	/** The PC ANE shim that stands in for the Kakao SDK reads the private server
	 * URL from wfshim_server.txt next to the game exe. Reuse whatever the user
	 * set as a mod's serverUrl so the URL lives in one place only. */
	static function writeShimServer(bundleDir:String, mods:Array<Mod>, log:String->Void):Void {
		for (m in mods) {
			if (!ModConfig.isEnabled(m)) continue;
			for (spec in m.config) {
				if (!Util.eqi(spec.key, "serverUrl")) continue;
				var url = StringTools.trim(ModConfig.get(m.id, spec));
				if (url.length == 0) continue;
				Util.writeText(Util.join([bundleDir, "wfshim_server.txt"]), url + "\r\n");
				log('Kakao SDK shim server URL: $url (wfshim_server.txt)');
				return;
			}
		}
		log("No serverUrl mod config found; the Kakao SDK shim falls back to http://127.0.0.1:8000.");
	}
}




