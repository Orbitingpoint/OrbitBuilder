package ob.build;

import sys.FileSystem;
import haxe.io.Bytes;
import haxe.io.BytesBuffer;
import haxe.io.Path;
import haxe.zip.Uncompress;

/** Puts the enabled mods in the game: as3 ones through FFDec's whole-class replace, swf ones as they are. */
class CodePatcher {
	/**
	 * The enabled mods that apply to this build. Throws when two of them replace
	 * the same class or a tool they need is missing, so a build can check this
	 * before its slow steps.
	 */
	public static function select(mods:Array<Mod>, s:ObSettings, log:String->Void):Array<Mod> {
		var enabled = new Array<Mod>();
		var seen = new Map<String, Mod>();
		for (m in mods) {
			if (!ModConfig.isEnabled(m)) continue;
			if (m.platform != "all" && m.platform != "pc") {
				log('[${m.id}] skipped (platform ${m.platform})');
				continue;
			}
			for (p in m.patches) {
				if (seen.exists(p.target)) throw 'Mods "${seen.get(p.target).name}" and "${m.name}" both replace ${p.target}; enable only one.';
				seen.set(p.target, m);
			}
			enabled.push(m);
		}
		if (![for (m in enabled) m.patches.length > 0].contains(true)) return enabled;
		if (!Util.toolExists(s.javaExe)) throw 'Java not found: ${s.javaExe} (Tools > Tool paths and build settings).';
		if (!Util.toolExists(s.ffdecJar)) throw 'FFDec jar not found: ${s.ffdecJar} (Tools > Tool paths and build settings).';
		return enabled;
	}

	/** Applies the given mods (from select). */
	public static function apply(swf:Bytes, enabled:Array<Mod>, s:ObSettings, workdir:String, log:String->Void):Bytes {
		if (enabled.length == 0) {
			log("No code mods enabled.");
			return swf;
		}
		var replacing = [for (m in enabled) if (m.code == null) m];
		if (replacing.length > 0) swf = replace(swf, replacing, s, workdir, log);
		var adding = [for (m in enabled) if (m.code != null) m];
		return adding.length == 0 ? swf : add(swf, adding, log);
	}

	/** Adds the code of each mod as DoABC tags of its own, which run when the game starts. */
	static function add(swf:Bytes, mods:Array<Mod>, log:String->Void):Bytes {
		var game = Swf.parseCws(swf);
		var tags = new BytesBuffer();
		for (m in mods) {
			var own = Swf.parseCws(m.code).body;
			var found = Swf.listAbc(own);
			if (found.length == 0) throw 'Mod "${m.name}" has no code in its .swf.';
			for (a in found) {
				var tag = Swf.abcTag(m.id, own.sub(a.abcStart, a.contentStart + a.contentLen - a.abcStart));
				tags.addBytes(tag, 0, tag.length);
			}
			log('[swf ${m.id}] ${m.name} added');
		}
		var result = Swf.toCws(game.ver, Swf.addTags(game.body, tags.getBytes()));
		Swf.validateCws(result, log);
		return result;
	}

	/** Replaces every class of the given mods in one FFDec run. */
	static function replace(swf:Bytes, enabled:Array<Mod>, s:ObSettings, workdir:String, log:String->Void):Bytes {
		Util.mkdirs(workdir);
		var total = 0;
		for (m in enabled) total += m.patches.length;
		var cur = Util.join([workdir, "codebase.swf"]);
		Util.writeBytes(cur, swf);
		var args = new StringBuf();
		var sources = new Map<String, String>();
		var step = 0;
		for (m in enabled) {
			for (c in m.config) log('  [as3 ${m.id}] ${c.key} = ${ModConfig.get(m.id, c)}');
			for (p in m.patches) {
				step++;
				var asName = "code_" + m.id + "_" + step + ".as";
				var asFile = Util.join([workdir, asName]);
				Util.writeText(asFile, ModConfig.expand(p.source, m.id, m.config));
				args.add(p.target + "\n" + asFile + "\n");
				sources.set(asName, m.name);
				log('[as3 ${m.id}] ${m.name} -> ${p.target} ($step/$total)');
			}
		}
		// One run for all classes: FFDec spends most of its time opening and saving the 31MB SWF.
		var next = Util.join([workdir, "patched.swf"]);
		var argsFile = Util.join([workdir, "replace.args.txt"]);
		Util.writeText(argsFile, args.toString());
		log('Recompiling $total class${total == 1 ? "" : "es"} with FFDec, this takes a while...');
		var started = Sys.time();
		var res = Proc.run(s.javaExe, ["-Xmx4G", "-jar", s.ffdecJar, "-air", "-replace", cur, next, argsFile], null, log, 20 * 60 * 1000, false);
		if (res.timedOut) throw "FFDec timed out after 20 min.";
		if (res.exitCode != 0 || !FileSystem.exists(next)) {
			var at = lastSource(res.stdout + "\n" + res.stderr, sources);
			throw 'FFDec failed (exit ${res.exitCode})${at == null ? "" : " in mod " + at}: ${lastLine(res.stderr + res.stdout)}';
		}
		log('All $total class${total == 1 ? "" : "es"} replaced in ${Util.elapsed(started)}.');
		cur = next;
		var result = Util.readBytes(cur);
		Swf.validateCws(result, log);
		return result;
	}

	/** The mod whose source FFDec was on when it stopped ("Replacing: <file>"). */
	static function lastSource(output:String, sources:Map<String, String>):Null<String> {
		var found:Null<String> = null;
		for (line in output.split("\n")) {
			if (line.indexOf("Replacing: ") != 0) continue;
			var name = sources.get(Util.fileName(StringTools.trim(line.substr(11))));
			if (name != null) found = name;
		}
		return found;
	}

	static function lastLine(s:String):String {
		var t = StringTools.trim(s);
		if (t.length == 0) return "";
		var lines = t.split("\n");
		return StringTools.trim(lines[lines.length - 1]);
	}
}




