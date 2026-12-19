package ob.build;

import haxe.io.Bytes;
import haxe.io.BytesBuffer;

/**
 * The two changes the CN 1.8.1 client needs in a desktop window. It is not
 * obfuscated the way 0.0.81 is, so this edits its bytecode directly instead of
 * recompiling classes with FFDec:
 *
 *  - every stage.fullScreenWidth/Height becomes stageWidth/Height, so the game
 *    lays itself out for its window instead of the whole monitor;
 *  - ScreenSizeSection.get_imageScale always answers Medium. Below 1440 pixels
 *    of height the game asks for small art, which GlobalPoint's game files do
 *    not have ("Insufficient data").
 */
class CnPatch {
	public static function apply(swf:Bytes, target:PatchTarget, log:String->Void):Bytes {
		var parsed = Swf.parseCws(swf);
		var loc = Swf.findAbc(parsed.body, target.abcName);
		var abc = parsed.body.sub(loc.abcStart, loc.contentStart + loc.contentLen - loc.abcStart);
		var pools = AbcPoolReader.read(abc);

		mediumArt(abc, pools);
		rename(pools, "fullScreenWidth", "stageWidth");
		rename(pools, "fullScreenHeight", "stageHeight");

		var mns = AbcPoolWriter.writeMultinames(pools);
		var out = new BytesBuffer();
		out.addBytes(abc, 0, pools.mnCountPos);
		out.addBytes(mns, 0, mns.length);
		out.addBytes(abc, pools.mnPoolEnd, abc.length - pools.mnPoolEnd);
		var body = Swf.replaceAbc(parsed.body, loc, out.getBytes());

		// The extensions are SWF version 51 and adt refuses a main SWF older than them.
		var ver = parsed.ver < 51 ? 51 : parsed.ver;
		var result = Swf.toCws(ver, body);
		Swf.validateCws(result, log);
		log("Layout follows the window, medium art always.");
		return result;
	}

	static function rename(p:AbcPools, from:String, to:String):Void {
		var name = p.strVal.indexOf(to);
		var found = named(p, from);
		if (name < 1 || found.length != 1) throw 'Unsupported 1.8.1 client: expected one $from, found ${found.length}.';
		p.mns[found[0]].nameIdx = name;
	}

	/**
	 * The method's tail is `return ImageScale.Small; ... return ImageScale.Medium;`.
	 * That byte sequence has to exist exactly once, and the first return is
	 * pointed at Medium.
	 */
	static function mediumArt(abc:Bytes, p:AbcPools):Void {
		var hits = new Array<Int>();
		var medium:Bytes = null;
		for (cls in named(p, "ImageScale")) for (s in named(p, "Small")) for (m in named(p, "Medium")) {
			var small = getStatic(cls, s), other = getStatic(cls, m);
			if (small.length != other.length) continue;
			// returnvalue, then a jump (opcode + 3 bytes) between the two returns
			for (at in find(abc, small, p.mnPoolEnd)) {
				var next = at + small.length;
				if (next + 4 + other.length > abc.length || abc.get(next) != 0x10) continue;
				if (abc.sub(next + 4, other.length).compare(other) != 0) continue;
				hits.push(at);
				medium = other;
			}
		}
		if (hits.length != 1) throw 'Unsupported 1.8.1 client: expected one image size choice, found ${hits.length}.';
		abc.blit(hits[0], medium, 0, medium.length);
	}

	/** getlex class; getproperty name; returnvalue */
	static function getStatic(cls:Int, name:Int):Bytes {
		var b = new BytesBuffer();
		b.addByte(0x60);
		AbcIo.writeU30(b, cls);
		b.addByte(0x66);
		AbcIo.writeU30(b, name);
		b.addByte(0x48);
		return b.getBytes();
	}

	static function named(p:AbcPools, name:String):Array<Int> {
		return [for (i in 1...p.mnCount) if (p.mns[i].hasName && p.strVal[p.mns[i].nameIdx] == name) i];
	}

	static function find(d:Bytes, what:Bytes, from:Int):Array<Int> {
		var out = new Array<Int>();
		var first = what.get(0);
		for (i in from...d.length - what.length + 1) {
			if (d.get(i) != first) continue;
			var k = 1;
			while (k < what.length && d.get(i + k) == what.get(k)) k++;
			if (k == what.length) out.push(i);
		}
		return out;
	}
}
