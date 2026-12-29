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
		add(new FlxSprite().loadGraphic(Paths.image('mainmenu/mm_fondo')));
		add(new FlxSprite(20, 15).loadGraphic(Paths.image('mainmenu/mm_cuadro')));
		loadSongs();
		FlxG.mouse.visible = true;
		showSongs();
	}

	function loadSongs()
	{
		songs = [];
		page = 0;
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
	}

	function put(obj:flixel.FlxBasic)
	{
		ui.push(obj);
		add(obj);
	}

	function text(x:Float, y:Float, w:Float, value:String, size:Int, color:FlxColor = 0xFF000860):FlxText
	{
		var t = new FlxText(x, y, w, value, size);
		t.setFormat(Paths.font('phantom.ttf'), size, color, CENTER);
		put(t);
		return t;
	}

	function button(x:Float, y:Float, w:Int, label:String, run:Void->Void)
	{
		var box = new FlxSprite(x, y).makeGraphic(w, 80, FlxColor.TRANSPARENT);
		put(box);
		// bordes aparte: solo se estira el centro
		var left = new FlxSprite(x, y).loadGraphic(Paths.image('mainmenu/mm_izq'));
		var right = new FlxSprite(x, y).loadGraphic(Paths.image('mainmenu/mm_der'));
		right.x = x + w - right.width;
		var gap:Int = 0;
		var middle = new FlxSprite(x + left.width + gap, y).loadGraphic(Paths.image('mainmenu/mm_centro'));
		middle.setGraphicSize(Std.int(Math.max(1, w - left.width - right.width - gap * 2)), 80);
		middle.updateHitbox();
		put(left);
		put(middle);
		put(right);
		text(x, y + 22, w, label, 28, FlxColor.WHITE);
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
				showMenu();
			});
		}
		if (songs.length > 4)
			button(520, 520, 240, 'Mas', function() {
				page = (page + 1) % Math.ceil(songs.length / 4);
				showSongs();
			});
		button(40, 620, 240, 'Salir', leave);
		button(340, 620, 420, 'Importar musica', importMusic);
		button(800, 620, 420, 'Importar mod', importMod);
	}

	var dialog:lime.ui.FileDialog;

	// Abre el selector de archivos de Android
	function importFile(done:haxe.io.Bytes->Void)
	{
		dialog = new lime.ui.FileDialog();
		dialog.onOpen.add(function(res) {
			try
				done(res)
			catch (e:Dynamic)
				text(0, 580, FlxG.width, 'Error: $e', 24);
			return;
		});
		dialog.open(null, null, 'Importar');
	}

	function freeName(base:String, exists:String->Bool):String
	{
		var i:Int = 1;
		while (exists(base + i)) i++;
		return base + i;
	}

	function importMusic()
	{
		importFile(function(bytes) {
			if (bytes.getString(0, 4) != 'OggS')
			{
				text(0, 580, FlxG.width, 'La musica tiene que ser .ogg', 24);
				return;
			}
			var name:String = freeName('cancion-', function(n) return FileSystem.exists(Paths.mods(n)));
			var dir:String = Paths.mods(name + '/songs/' + name);
			FileSystem.createDirectory(dir);
			File.saveBytes(dir + '/Inst.ogg', bytes);
			loadSongs();
			showSongs();
		});
	}

	function importMod()
	{
		importFile(function(bytes) {
			var entries = haxe.zip.Reader.readZip(new haxe.io.BytesInput(bytes));
			var loose:Bool = false;
			var folders:Array<String> = ['pack.json', 'data', 'songs', 'images', 'weeks', 'characters', 'stages', 'scripts', 'music', 'sounds', 'fonts'];
			for (entry in entries)
				if (folders.contains(entry.fileName.split('/')[0])) loose = true;
			var prefix:String = loose ? freeName('mod-', function(n) return FileSystem.exists(Paths.mods(n))) + '/' : '';
			for (entry in entries)
			{
				var path:String = entry.fileName;
				if (path.endsWith('/') || path.indexOf('..') >= 0) continue;
				var target:String = Paths.mods(prefix + path);
				FileSystem.createDirectory(haxe.io.Path.directory(target));
				File.saveBytes(target, haxe.zip.Reader.unzip(entry));
			}
			loadSongs();
			showSongs();
			text(0, 580, FlxG.width, 'Mod importado', 24);
		});
	}

	function importImage(title:String, slots:Array<String>, slot:String)
	{
		importFile(function(bytes) {
			if (bytes.length < 8 || bytes.getString(1, 3) != 'PNG')
			{
				message = 'Elige una imagen PNG.';
				section(title, slots);
				return;
			}
			var name:String = freeName('imagen-', function(n) return FileSystem.exists(importPath() + n + '.png'));
			File.saveBytes(importPath() + name + '.png', bytes);
			var apply = function() {
				ownMod();
				message = use(slot, name + '.png');
				section(title, slots);
			};
			if (slot != 'Jugador' && slot != 'Oponente')
			{
				apply();
				return;
			}
			// los personajes necesitan tambien su XML
			info = text(0, 640, FlxG.width, 'Ahora elige el XML', 24);
			importFile(function(xml) {
				File.saveBytes(importPath() + name + '.xml', xml);
				apply();
			});
		});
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
			button(100, 220, 300, 'Menu', showMenu);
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
				needsVoices: false, speed: 2, offset: 0, player1: has('characters/$id-player.json') ? '$id-player' : 'bf',
				player2: has('characters/$id-rival.json') ? '$id-rival' : 'dad', gfVersion: 'gf', stage: has('stages/$id.json') ? id : 'stage'}));
			var week:String = base + 'weeks/$id.json';
			FileSystem.createDirectory(base + 'weeks');
			File.saveContent(week, Json.stringify({songs: [([song.name, has('images/icons/icon-$id-fp.png') ? '$id-fp' : 'dad', [255, 191, 0]] : Array<Dynamic>)],
				weekCharacters: ['dad', 'bf', 'gf'], weekBackground: 'stage', weekName: song.name, storyName: song.name, difficulties: 'Normal',
				weekBefore: 'tutorial', startUnlocked: true, hideStoryMode: !has('images/storymenu/$id.png'), hideFreeplay: false}));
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

	var colorIndex:Int = 0;
	var message:String = '';

	function songId():String
		return Paths.formatToSongPath(songs[sel].name);

	function modPath(key:String):String
		return Paths.mods((songs[sel].mod == '' ? '' : songs[sel].mod + '/') + key);

	function has(key:String):Bool
		return FileSystem.exists(modPath(key));

	function importPath():String
		return Paths.mods() + '../importar/';

	function makeDir(key:String)
		FileSystem.createDirectory(modPath(key));

	// Los extras necesitan una carpeta de mod propia
	function ownMod()
	{
		var song = songs[sel];
		if (song.mod != '') return;
		var id:String = songId();
		var target:String = Paths.mods(id + '/songs/' + id);
		FileSystem.createDirectory(target);
		File.copy(Paths.mods('songs/' + song.name + '/Inst.ogg'), target + '/Inst.ogg');
		songs[sel] = {mod: id, name: song.name};
		Mods.currentModDirectory = id;
	}

	function showMenu()
	{
		wipe();
		text(0, 30, FlxG.width, songs[sel].name, 44);
		var names:Array<String> = ['Frames', 'Song', 'Chart', 'Icons', 'Background', 'Images', 'Options'];
		var runs:Array<Void->Void> = [
			function() section('Frames', ['Jugador', 'Oponente']),
			showSongs,
			showRecord,
			function() section('Icons', ['Icono jugador', 'Icono oponente', 'Icono Freeplay']),
			function() section('Background', ['Elegir fondo']),
			function() section('Images', ['Boton Story Mode']),
			function() section('Options', ['Icono del mod', 'Color del mod'])
		];
		for (i in 0...7)
			button(i % 2 == 0 ? 200 : 680, 130 + Std.int(i / 2) * 110, 400, names[i], runs[i]);
		button(680, 460, 400, 'Salir', leave);
	}

	function section(title:String, slots:Array<String>)
	{
		wipe();
		text(0, 30, FlxG.width, title, 44);
		info = text(40, 100, FlxG.width - 80, message == '' ? 'Pon tus archivos en .SoreSlice/importar' : message, 26);
		message = '';
		for (i in 0...slots.length)
		{
			var slot:String = slots[i];
			button(340, 180 + i * 110, 600, slot, function() {
				if (slot == 'Color del mod')
				{
					ownMod();
					colorIndex = (colorIndex + 1) % 5;
					writePack();
					message = 'Color: ' + ['Amarillo', 'Azul', 'Verde', 'Rosa', 'Morado'][colorIndex];
					section(title, slots);
				}
				else
					picker(title, slots, slot, 0);
			});
		}
		button(40, 620, 240, 'Menu', showMenu);
	}

	function picker(title:String, slots:Array<String>, slot:String, first:Int)
	{
		wipe();
		text(0, 30, FlxG.width, slot + ': elige un PNG', 40);
		FileSystem.createDirectory(importPath());
		var files:Array<String> = [for (f in FileSystem.readDirectory(importPath())) if (f.toLowerCase().endsWith('.png')) f];
		if (files.length == 0)
			text(40, 250, FlxG.width - 80, 'No hay imagenes en .SoreSlice/importar', 30);
		for (i in 0...4)
		{
			if (first + i >= files.length) break;
			var file:String = files[first + i];
			button(240, 110 + i * 100, 800, file, function() {
				try
				{
					ownMod();
					message = use(slot, file);
				}
				catch (e:Dynamic)
					message = 'Error: $e';
				section(title, slots);
			});
		}
		if (files.length > 4)
			button(520, 520, 240, 'Mas', function() picker(title, slots, slot, first + 4 >= files.length ? 0 : first + 4));
		button(40, 620, 240, 'Atras', function() section(title, slots));
		button(800, 620, 420, 'Importar', function() importImage(title, slots, slot));
	}

	function use(slot:String, file:String):String
	{
		var id:String = songId();
		var from:String = importPath() + file;
		switch (slot)
		{
			case 'Jugador' | 'Oponente':
				return character(slot == 'Jugador', from);
			case 'Icono jugador':
				icon(from, 'bf');
			case 'Icono oponente':
				icon(from, 'dad');
			case 'Icono Freeplay':
				icon(from, id + '-fp');
			case 'Elegir fondo':
				makeDir('images');
				makeDir('stages');
				resize(from, modPath('images/fondo_$id.png'), 1920, 1080, true);
				File.saveContent(modPath('stages/$id.json'), Json.stringify({directory: '', defaultZoom: 0.9, boyfriend: [770, 100], girlfriend: [400, 130],
					opponent: [100, 100], hide_girlfriend: false, camera_boyfriend: [0, 0], camera_opponent: [0, 0], camera_girlfriend: [0, 0], camera_speed: 1}));
				File.saveContent(modPath('stages/$id.lua'),
					"function onCreate()\n makeLuaSprite('fondo', 'fondo_" + id + "', -320, -180)\n addLuaSprite('fondo', false)\nend\n");
			case 'Boton Story Mode':
				makeDir('images/storymenu');
				resize(from, modPath('images/storymenu/$id.png'), 400, 120, false);
			case 'Icono del mod':
				resize(from, modPath('pack.png'), 150, 150, false);
				writePack();
		}
		return 'Listo. Graba o carga el chart y toca Guardar.';
	}

	function writePack()
	{
		var colors:Array<Array<Int>> = [[255, 191, 0], [0, 100, 255], [40, 200, 80], [255, 90, 170], [150, 60, 220]];
		File.saveContent(modPath('pack.json'), Json.stringify({name: songs[sel].name, description: 'Hecho con Sore-Slice', color: colors[colorIndex], runsGlobally: false}));
	}

	function icon(from:String, name:String)
	{
		makeDir('images/icons');
		var src = openfl.display.BitmapData.fromFile(from);
		var out = new openfl.display.BitmapData(300, 150, true, 0);
		var k:Float = Math.min(150 / src.width, 150 / src.height);
		var double:Bool = src.width >= src.height * 1.8; // ya trae normal y perdiendo
		if (double) k = Math.min(300 / src.width, 150 / src.height);
		for (i in 0...(double ? 1 : 2))
			out.draw(src, new openfl.geom.Matrix(k, 0, 0, k, i * 150, 0), null, null, null, true);
		File.saveBytes(modPath('images/icons/icon-$name.png'), out.encode(out.rect, new openfl.display.PNGEncoderOptions()));
	}

	function resize(from:String, to:String, w:Int, h:Int, cover:Bool)
	{
		var src = openfl.display.BitmapData.fromFile(from);
		var out = new openfl.display.BitmapData(w, h, true, 0);
		var k:Float = cover ? Math.max(w / src.width, h / src.height) : Math.min(w / src.width, h / src.height);
		out.draw(src, new openfl.geom.Matrix(k, 0, 0, k, (w - src.width * k) / 2, (h - src.height * k) / 2), null, null, null, true);
		File.saveBytes(to, out.encode(out.rect, new openfl.display.PNGEncoderOptions()));
	}

	// Personaje: un PNG y su XML con el mismo nombre
	function character(player:Bool, png:String):String
	{
		var xml:String = png.substr(0, png.length - 4) + '.xml';
		if (!FileSystem.exists(xml)) return 'Falta el XML con el mismo nombre que el PNG.';
		var raw:String = File.getContent(xml);
		var names:Array<String> = [];
		var digits:EReg = ~/[0-9]{3,4}$/;
		for (node in Xml.parse(raw.substr(raw.indexOf('<'))).firstElement().elementsNamed('SubTexture'))
		{
			var name:String = digits.replace(node.get('name'), '');
			if (!names.contains(name)) names.push(name);
		}
		if (names.length == 0) return 'Ese XML no tiene animaciones.';
		function find(word:String, miss:Bool):Null<String>
		{
			for (n in names)
				if (n.toLowerCase().indexOf(word) >= 0 && (n.toLowerCase().indexOf('miss') >= 0) == miss)
					return n;
			return null;
		}
		var idle:String = find('idle', false) ?? names[0];
		var anims:Array<Dynamic> = [{anim: 'idle', name: idle, fps: 24, loop: false, indices: [], offsets: [0, 0]}];
		for (dir in ['left', 'down', 'up', 'right'])
		{
			var sing:String = find(dir, false) ?? idle;
			var anim:String = 'sing' + dir.toUpperCase();
			anims.push({anim: anim, name: sing, fps: 24, loop: false, indices: [], offsets: [0, 0]});
			anims.push({anim: anim + 'miss', name: find(dir, true) ?? sing, fps: 24, loop: false, indices: [], offsets: [0, 0]});
		}
		var cname:String = songId() + (player ? '-player' : '-rival');
		makeDir('images/characters');
		makeDir('characters');
		File.copy(png, modPath('images/characters/$cname.png'));
		File.copy(xml, modPath('images/characters/$cname.xml'));
		File.saveContent(modPath('characters/$cname.json'), Json.stringify({animations: anims, image: 'characters/$cname', scale: 1, sing_duration: 4,
			healthicon: player ? 'bf' : 'dad', position: [0, 0], camera_position: [0, 0], flip_x: false, no_antialiasing: false,
			healthbar_colors: player ? [49, 176, 209] : [175, 102, 206], vocals_file: ''}));
		return 'Personaje listo. Ahora toca Chart y Guardar.';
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
