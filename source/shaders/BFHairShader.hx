package shaders;

import flixel.system.FlxAssets.FlxShader;

// Cambia solo los celestes claros del pelo de BF
class BFHairShader extends FlxShader
{
	@:glFragmentSource('
		#pragma header
		uniform float uHue;
		uniform float uSat;
		uniform float uVal;

		void main()
		{
			vec4 color = flixel_texture2D(bitmap, openfl_TextureCoordv);
			if (color.a > 0.0)
			{
				vec3 c = color.rgb / color.a;
				float high = max(c.r, max(c.g, c.b));
				float delta = high - min(c.r, min(c.g, c.b));
				if (high > 0.84 && delta > high * 0.35 && c.b >= high)
				{
					float hue = c.g >= c.r ? 240.0 - 60.0 * (c.g - c.r) / delta : 240.0 + 60.0 * (c.r - c.g) / delta;
					if (hue >= 175.0 && hue <= 228.0)
					{
						float sat = clamp(delta / high * uSat, 0.0, 1.0);
						vec3 rgb = clamp(abs(mod(uHue / 60.0 + vec3(0.0, 4.0, 2.0), 6.0) - 3.0) - 1.0, 0.0, 1.0);
						color.rgb = high * uVal * mix(vec3(1.0), rgb, sat) * color.a;
					}
				}
			}
			gl_FragColor = color;
		}
	')
		public function new()
	{
		super();
	}

	public static function make(name:String):BFHairShader
	{
		var values:Array<Float> = switch (name)
		{
			case 'Rojo': [0, 1.2, 1];
			case 'Naranja': [28, 1.2, 1];
			case 'Amarillo': [52, 1.2, 1];
			case 'Verde': [120, 1, 0.9];
			case 'Morado': [275, 1, 1];
			case 'Rosa': [325, 0.9, 1];
			case 'Negro': [240, 0.3, 0.3];
			case 'Blanco': [210, 0.08, 1];
			default: null;
		}
		if (values == null) return null;
		var shader = new BFHairShader();
		shader.uHue.value = [values[0]];
		shader.uSat.value = [values[1]];
		shader.uVal.value = [values[2]];
		return shader;
	}
}
