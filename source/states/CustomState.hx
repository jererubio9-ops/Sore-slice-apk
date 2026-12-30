package states;

import objects.Character;
import shaders.BFHairShader;

class CustomState extends MusicBeatState
{
	var bf:Character;
	var label:FlxText;
	var swatches:Array<FlxSprite> = [];
	var exit:FlxSprite;
	var names:Array<String> = ['Original', 'Rojo', 'Naranja', 'Amarillo', 'Verde', 'Morado', 'Rosa', 'Negro', 'Blanco'];
	var colors:Array<FlxColor> = [0xFF50A5EB, 0xFFFF3030, 0xFFFF8C1A, 0xFFFFDD20, 0xFF30C840, 0xFF9B40E0, 0xFFFF60B0, 0xFF30303A, 0xFFF4F4F4];

	override function create()
	{
		super.create();
		var bg = new FlxSprite().loadGraphic(Paths.image('menuDesat'));
		bg.color = 0xFFFDE871;
		bg.setGraphicSize(FlxG.width, FlxG.height);
		bg.updateHitbox();
		add(bg);

		bf = new Character(120, 200, 'bf', true);
		add(bf);

		label = new FlxText(600, 80, 620, '', 36);
		label.setFormat(Paths.font('phantom.ttf'), 36, FlxColor.BLACK, CENTER);
		add(label);

		for (i in 0...names.length)
		{
			var swatch = new FlxSprite(660 + (i % 3) * 180, 180 + Std.int(i / 3) * 130).makeGraphic(140, 100, FlxColor.BLACK);
			add(swatch);
			add(new FlxSprite(swatch.x + 6, swatch.y + 6).makeGraphic(128, 88, colors[i]));
			swatches.push(swatch);
		}

		exit = new FlxSprite(940, 600).makeGraphic(260, 80, FlxColor.BLACK);
		add(exit);
		var exitText = new FlxText(940, 620, 260, 'Salir', 36);
		exitText.setFormat(Paths.font('phantom.ttf'), 36, FlxColor.WHITE, CENTER);
		add(exitText);

		FlxG.mouse.visible = true;
		refresh();
	}

	function refresh()
	{
		bf.shader = BFHairShader.make(ClientPrefs.data.bfHair);
		label.text = 'Pelo de BF: ' + ClientPrefs.data.bfHair;
	}

	function leave()
	{
		ClientPrefs.saveSettings();
		FlxG.mouse.visible = false;
		MusicBeatState.switchState(new MainMenuState());
	}

	override function update(elapsed:Float)
	{
		super.update(elapsed);
		if (bf.animation.curAnim != null && bf.animation.curAnim.finished) bf.dance();
		if (FlxG.mouse.justPressed)
		{
			for (i in 0...swatches.length)
				if (FlxG.mouse.overlaps(swatches[i]))
				{
					ClientPrefs.data.bfHair = names[i];
					FlxG.sound.play(Paths.sound('scrollMenu'));
					refresh();
				}
			if (FlxG.mouse.overlaps(exit)) leave();
		}
		if (controls.BACK) leave();
	}
}
