package options;

class SpamSettingsSubState extends BaseOptionsMenu
{
	public function new()
	{
		title = 'Spam';
		rpcTitle = 'Spam Settings Menu';

		addOption(new Option('Multi Touch',
			'If checked, you can tap all 4 arrows at the same time.',
			'multiTouch',
			BOOL));

		addOption(new Option('More Spammable Inputs',
			'One tap clears the stacked notes of that arrow. Based on DannyFNF mod.',
			'moreSpam',
			BOOL));

		var option:Option = new Option('Spam ms',
			'Stack window in ms.',
			'spamMs',
			INT);
		option.minValue = 50;
		option.maxValue = 300;
		option.changeValue = 10;
		option.scrollSpeed = 100;
		option.displayFormat = '%v ms';
		addOption(option);

		super();
	}
}
