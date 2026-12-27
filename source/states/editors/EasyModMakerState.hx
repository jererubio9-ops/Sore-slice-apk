package states.editors;

import backend.Song;
import backend.Difficulty;
import states.PlayState;
import states.LoadingState;
import sys.FileSystem;
import sys.io.File;
import haxe.Json;

class EasyModMakerState extends MusicBeatState
{
	var ui:Array<flixel.FlxBasic> = [];
	var buttons:Array<{box:FlxSprite, run:Void->Void}> = [];
	var songs:Array<{mod:String, name:String}> = [];
	var notes:Array<Array<Float>> = [];
	var held:Map<Int, Array<Float>> = [];
	var page:Int = 0;
	var sel:Int = -1;
	var bpm:Int = 120;
	var recording:Bool = false;
	var info:FlxText;
	var colors:Array<FlxColor> = [0xFF9036AD, 0xFF00E9FF, 0xFFFFE900, 0xFF00FF00];

	override function create()
	{
		super.create();
		if (FlxG.sound.music != null) FlxG.sound.music.stop();
		add(new FlxSprite().makeGraphic(FlxG.width, FlxG.height, 0xFF2B2410));
		var root:String = Paths.mods();
		var mods:Array<String> = [''];
		if (FileSystem.exists(root))
			for (f in FileSystem.readDirectory(root))
				if (f != 'songs' && FileSystem.exists(root + f + '/songs')) mods.push(f);
		for (mod in mods)
		{
			var dir:String = root + (mod == '' ? '' : mod + '/') + 'songs';
			if (!FileSystem.exists(dir)) continue;
			for (s in FileSystem.readDirectory(dir))
				if (FileSystem.exists('$dir/$s/Inst.ogg')) songs.push({mod: mod, name: s});
		}
		FlxG.mouse.visible = true;
		showSongs();
	}

	function put(obj:flixel.FlxBasic)
	{
		ui.push(obj);
		add(obj);
	}

	function text(x:Float, y:Float, w:Float, value:String, size:Int, color:FlxColor = FlxColor.WHITE):FlxText
	{
		var t = new FlxText(x, y, w, value, size);
		t.setFormat(Paths.font('phantom.ttf'), size, color, CENTER);
		put(t);
		return t;
	}

	function button(x:Float, y:Float, w:Int, label:String, run:Void->Void)
	{
		var box = new FlxSprite(x, y).makeGraphic(w, 80, 0xFFFFBF00);
		put(box);
		text(x, y + 22, w, label, 28, FlxColor.BLACK);
		buttons.push({box: box, run: run});
	}

	function wipe()
	{
		for (obj in ui)
		{
			remove(obj, true);
			obj.destroy();
		}
		ui = [];
		buttons = [];
	}

	function showSongs()
	{
		wipe();
		text(0, 20, FlxG.width, '1. Elige tu cancion', 44);
		if (songs.length == 0)
			text(80, 200, FlxG.width - 160, 'No hay canciones.\nPon tu archivo en:\nmods/songs/mi-cancion/Inst.ogg', 32);
		for (i in 0...4)
		{
			var n = page * 4 + i;
			if (n >= songs.length) break;
			button(240, 110 + i * 100, 800, songs[n].name, function() {
				sel = n;
				Mods.currentModDirectory = songs[n].mod;
				notes = [];
				showRecord();
			});
		}
		if (songs.length > 4)
			button(520, 520, 240, 'Mas', function() {
				page = (page + 1) % Math.ceil(songs.length / 4);
				showSongs();
			});
		button(40, 620, 240, 'Salir', leave);
	}

	function showRecord()
	{
		wipe();
		info = text(0, 20, FlxG.width, '2. Toca Grabar y marca las flechas abajo', 32);
		if (!recording)
		{
			button(100, 100, 120, '-', function() { bpm = Std.int(Math.max(40, bpm - 1)); showRecord(); });
			text(230, 120, 260, 'BPM $bpm', 32);
			button(500, 100, 120, '+', function() { bpm++; showRecord(); });
			button(700, 100, 440, 'Grabar', start);
			button(100, 220, 300, 'Canciones', showSongs);
			if (notes.length > 0)
			{
				button(490, 220, 300, 'Guardar', function() save(false));
				button(880, 220, 300, 'Probar', function() save(true));
			}
		}
		else
			button(490, 100, 300, 'Terminar', stop);
		for (l in 0...4)
		{
			var pad = new FlxSprite(l * 320 + 8, 380).makeGraphic(304, 320, colors[l]);
			put(pad);
			text(l * 320, 510, 320, ['IZQ', 'ABAJO', 'ARRIBA', 'DER'][l], 40, FlxColor.BLACK);
		}
	}

	function start()
	{
		notes = [];
		held = [];
		recording = true;
		showRecord();
		FlxG.sound.playMusic(Paths.inst(songs[sel].name), 1, false);
		FlxG.sound.music.onComplete = stop;
	}

	function stop()
	{
		if (!recording) return;
		recording = false;
		held = [];
		if (FlxG.sound.music != null)
		{
			FlxG.sound.music.onComplete = null;
			FlxG.sound.music.stop();
		}
		showRecord();
		info.text = '3. Listo: ${notes.length} flechas. Guardar o Probar';
	}

	function press(id:Int, x:Float, y:Float)
	{
		if (y < 380) return;
		var note:Array<Float> = [FlxG.sound.music.time, Std.int(Math.min(3, Math.max(0, x / 320))), 0];
		notes.push(note);
		held.set(id, note);
	}

	function release(id:Int)
	{
		var note = held.get(id);
		if (note == null) return;
		var length:Float = FlxG.sound.music.time - note[0];
		if (length > 220) note[2] = length;
		held.remove(id);
	}

	function save(play:Bool)
	{
		try
		{
			var song = songs[sel];
			var id:String = Paths.formatToSongPath(song.name);
			var base:String = Paths.mods(song.mod == '' ? '' : song.mod + '/');
			var section:Float = 240000 / bpm;
			var last:Float = 0;
			for (n in notes) last = Math.max(last, n[0]);
			var sections:Array<Dynamic> = [];
			for (i in 0...Std.int(last / section) + 1)
				sections.push({sectionNotes: [], sectionBeats: 4, mustHitSection: true});
			for (n in notes) sections[Std.int(n[0] / section)].sectionNotes.push(n);
			FileSystem.createDirectory(base + 'data/' + id);
			var chart:String = base + 'data/$id/$id.json';
			if (FileSystem.exists(chart)) File.copy(chart, chart + '.backup');
			File.saveContent(chart, Json.stringify({format: 'psych_v1', song: song.name, notes: sections, events: [], bpm: bpm,
				needsVoices: false, speed: 2, offset: 0, player1: 'bf', player2: 'dad', gfVersion: 'gf', stage: 'stage'}));
			var week:String = base + 'weeks/$id.json';
			if (!FileSystem.exists(week))
			{
				FileSystem.createDirectory(base + 'weeks');
				File.saveContent(week, Json.stringify({songs: [([song.name, 'dad', [255, 191, 0]] : Array<Dynamic>)],, weekCharacters: ['dad', 'bf', 'gf'],
					weekBackground: 'stage', weekName: song.name, storyName: song.name, difficulties: 'Normal', weekBefore: 'tutorial',
					startUnlocked: true, hideStoryMode: true, hideFreeplay: false}));
			}
			if (!play)
			{
				info.text = 'Guardado. Ya esta en Freeplay.';
				return;
			}
			Difficulty.resetList();
			PlayState.storyDifficulty = 1;
			PlayState.isStoryMode = false;
			Song.loadFromJson(id, id);
			LoadingState.loadAndSwitchState(new PlayState());
		}
		catch (e:Dynamic)
			info.text = 'No se pudo guardar: $e';
	}

	function leave()
		MusicBeatState.switchState(new MasterEditorMenu());

	override function update(elapsed:Float)
	{
		super.update(elapsed);
		if (recording)
		{
			#if mobile
			for (touch in FlxG.touches.list)
			{
				if (touch.justPressed) press(touch.touchPointID, touch.screenX, touch.screenY);
				if (touch.justReleased) release(touch.touchPointID);
			}
			#else
			if (FlxG.mouse.justPressed) press(0, FlxG.mouse.screenX, FlxG.mouse.screenY);
			if (FlxG.mouse.justReleased) release(0);
			#end
		}
		if (FlxG.mouse.justPressed)
			for (b in buttons)
				if (FlxG.mouse.overlaps(b.box))
				{
					b.run();
					return;
				}
		if (controls.BACK)
		{
			if (recording) stop();
			else leave();
		}
	}
}
