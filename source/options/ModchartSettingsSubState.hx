package options;

/**
 * Submenu for modcharting-related options.
 * Allows users to configure settings that affect modchart performance and quality.
 * Note: Modchart Manager is now automatically enabled when onInitModchart() function is detected.
 */
class ModchartSettingsSubState extends BaseOptionsMenu
{
	var rendererOptions:Array<Option> = [];
	var theoOptions:Array<Option> = [];
	var zoroOptions:Array<Option> = [];

	function refreshRendererOptions():Void
	{
		var list = rendererOptions.copy();
		if (ClientPrefs.data.modchartRenderer != 'Zoro') list = list.concat(theoOptions);
		if (ClientPrefs.data.modchartRenderer != 'Theo') list = list.concat(zoroOptions);
		setOptionsList(list);
	}

	public function new()
	{
		title = Language.getPhrase('options.menus.modchart.title', Language.getPhrase('modchart_menu', 'Modchart Settings'));
		rpcTitle = Language.getPhrase('options.menus.modchart.presence', 'Modchart Options Menu'); // for Discord Rich Presence

		var option:Option = new Option('Modchart Renderer', 'Choose automatic detection, the Plus/Theo renderer, or the Zoro renderer. Applies to the next song.', 'modchartRenderer', STRING, ['Theo', 'Auto', 'Zoro'], 'modchart_renderer');
		rendererOptions.push(option);
		option.onChange = refreshRendererOptions;

		option = new Option('Modchart Debug Overlay',
			'Shows modchart renderer stats.\nDisabled by default because it has a performance cost.', 'modchartDebug', BOOL);
		theoOptions.push(option);

		// 3D Camera option
		option = new Option('Enable 3D Cameras',
			'Enables or disables 3D camera functionality.\nDisabling this may improve performance by skipping 3D transformations.', 'camera3dEnabled', BOOL);
		theoOptions.push(option);

		// Optimize Holds option
		var option:Option = new Option('Optimize Hold Rendering',
			'Optimizes hold arrow rendering for better performance.\nNOT recommended for complex modcharts as holds may look incorrect.', 'optimizeHolds',
			BOOL);
		theoOptions.push(option);

		// Z Scale option
		var option:Option = new Option('Z-Axis Scale',
			'Scales the Z-axis values to control perceived depth.\nHigher values increase depth, lower values flatten it.', 'zScale', FLOAT);
		option.scrollSpeed = 10;
		option.minValue = 0.1;
		option.maxValue = 5.0;
		option.changeValue = 0.1;
		option.decimals = 1;
		theoOptions.push(option);

		option = new Option('Zoro Modifier Version', 'Choose the modifier formulas used by Zoro charts. A song can select its required version.', 'zoroModifierVersion', STRING, ['Original', 'Edwhak'], 'zoro_modifier_version');
		zoroOptions.push(option);
		option = new Option('Zoro Optimize Holds', 'Sample hold curves with fewer points. Faster, but curves may be less precise.', 'zoroOptimizeHolds', BOOL, null, 'zoro_optimize_holds');
		zoroOptions.push(option);

		var initial = rendererOptions.copy();
		if (ClientPrefs.data.modchartRenderer != 'Zoro') initial = initial.concat(theoOptions);
		if (ClientPrefs.data.modchartRenderer != 'Theo') initial = initial.concat(zoroOptions);
		for (item in initial) addOption(item);
		super();
	}
}

