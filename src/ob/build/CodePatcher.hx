package ob.build;

import sys.FileSystem;
import haxe.io.Bytes;
import haxe.io.Path;
import haxe.zip.Uncompress;

/** Runs enabled as3 mods through FFDec's whole-class replace. */
class CodePatcher {
	public static function apply(swf:Bytes, mods:Array<Mod>, s:ObSettings, workdir:String, log:String->Void):Bytes {
		var enabled = new Array<Mod>();
		var seen = new Map<String, Bool>();
		for (m in mods) {
			if (!ModConfig.isEnabled(m)) continue;
			if (m.platform != "all" && m.platform != "pc") {
				log('[as3 ${m.id}] skipped (platform ${m.platform})');
				continue;
			}
			for (p in m.patches) {
				if (seen.exists(p.target)) throw 'Multiple enabled mods target ${p.target}; enable only one.';
				seen.set(p.target, true);
			}
			enabled.push(m);
		}
		if (enabled.length == 0) {
			log("No code mods enabled.");
			return swf;
		}
		if (!Util.toolExists(s.javaExe)) throw 'Java not found: ${s.javaExe} (Tools > Tool paths and build settings).';
		if (!Util.toolExists(s.ffdecJar)) throw 'FFDec jar not found: ${s.ffdecJar} (Tools > Tool paths and build settings).';
		Util.mkdirs(workdir);
		var total = 0;
		for (m in enabled) total += m.patches.length;
		var cur = Util.join([workdir, "codebase.swf"]);
		Util.writeBytes(cur, swf);
		var step = 0;
		for (m in enabled) {
			for (c in m.config) log('  [as3 ${m.id}] ${c.key} = ${ModConfig.get(m.id, c)}');
			for (p in m.patches) {
				step++;
				var stem = "code_" + m.id + "_" + step;
				var next = Util.join([workdir, stem + ".swf"]);
				log('[as3 ${m.id}] ${m.name} -> ${p.target} ($step/$total, FFDec recompile, slow on 31MB SWF...)');
				var asFile = Util.join([workdir, stem + ".as"]);
				Util.writeText(asFile, ModConfig.expand(p.source, m.id, m.config));
				var argsFile = Util.join([workdir, stem + ".args.txt"]);
				Util.writeText(argsFile, p.target + "\n" + asFile + "\n");
				var res = Proc.run(s.javaExe, ["-Xmx4G", "-jar", s.ffdecJar, "-air", "-replace", cur, next, argsFile], null, log, 20 * 60 * 1000, false);
				if (res.timedOut) throw '[as3 ${m.id}] FFDec timed out after 20 min.';
				if (res.exitCode != 0 || !FileSystem.exists(next)) {
					throw '[as3 ${m.id}] FFDec failed (exit ${res.exitCode}): ${lastLine(res.stderr + res.stdout)}';
				}
				cur = next;
				log('[as3 ${m.id}] class replaced OK: ${p.target}');
			}
		}
		var result = Util.readBytes(cur);
		Swf.validateCws(result, log);
		return result;
	}

	static function lastLine(s:String):String {
		var t = StringTools.trim(s);
		if (t.length == 0) return "";
		var lines = t.split("\n");
		return StringTools.trim(lines[lines.length - 1]);
	}
}




