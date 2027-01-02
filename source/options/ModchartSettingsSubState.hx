package options;

class ModchartSettingsSubState extends BaseOptionsMenu
{
	public function new()
	{
		title = Language.getPhrase('options.menus.modchart.title', Language.getPhrase('modchart_menu', 'Modchart Settings'));
		rpcTitle = Language.getPhrase('options.menus.modchart.presence', 'Modchart Options Menu');
		addOption(new Option('Modchart Renderer', 'Choose PMR, Zoro compatibility, or automatic backend selection.', 'modchartRenderer', STRING, ['Auto', 'PMR', 'Zoro'], 'modchart_renderer'));
		addOption(new Option('PMR Optimize Holds', 'Uses fixed-width hold geometry. Horizontal holds can disappear. Disable for curved paths and 3D rotations.', 'optimizeHolds', BOOL, null, 'optimize_hold_rendering'));
		addOption(new Option('Zoro Modifier Version', 'Choose the modifier formulas used by Zoro charts. A song can select its required version.', 'zoroModifierVersion', STRING, ['Original', 'Edwhak'], 'zoro_modifier_version'));
		addOption(new Option('Zoro Optimize Holds', 'Sample hold curves with fewer points. Faster, but curves may be less precise.', 'zoroOptimizeHolds', BOOL, null, 'zoro_optimize_holds'));
		super();
	}
}
