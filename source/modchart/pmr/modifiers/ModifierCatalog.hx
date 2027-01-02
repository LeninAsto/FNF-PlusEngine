package modchart.pmr.modifiers;

import modchart.pmr.modifiers.scrolling.ReverseEffect;
import modchart.pmr.modifiers.oscillation.DrunkEffect;
import modchart.pmr.modifiers.oscillation.TipsyEffect;

import modchart.pmr.modifiers.oscillation.OscillationEffect;
import modchart.pmr.modifiers.perspective.PerspectiveEffect;
import modchart.pmr.modifiers.rotation.RotationEffect;
import modchart.pmr.modifiers.scrolling.ScrollingEffect;
import modchart.pmr.modifiers.spatial.ObjectEffect;
import modchart.pmr.modifiers.spatial.SpatialEffect;
import modchart.pmr.modifiers.trajectory.ShapeEffect;
import modchart.pmr.modifiers.trajectory.TrajectoryEffect;
import modchart.pmr.modifiers.visibility.VisibilityEffect;

class ModifierCatalog {
	public static function always(name:String):Bool {
		return name == 'paradiseColumnSwap' || name == 'legacyRotateZ';
	}

	public static function keepsPathStraight(effect:MotionModifier):Bool {
		if (effect is VisibilityEffect || effect is ReverseEffect) return true;
		if (!(effect is ScrollingEffect)) return false;
		return switch (cast(effect, ScrollingEffect).name) {
			case 'xmod','cmod','mmod','alternate','split','cross','downscroll','centered','centered2',
				'scrollAngleX','scrollAngleY','scrollAngleZ','xmode': true;
			default: false;
		}
	}

		public static function channel(name:String):String {
			return switch (name) {
				case 'x','y','z','fieldX','fieldY','fieldZ','fieldDepth','worldX','worldY','worldZ','worldViewX','worldViewY','worldViewZ',
					'fieldScale','fieldScaleX','fieldScaleY','fieldSkewX','fieldSkewY','fieldOriginX','fieldOriginY','fieldOriginZ',
					'fieldRotateX','fieldRotateY','fieldRotateZ','fieldRoll','fieldPitch','fieldYaw': 'field';
				case 'angleX','angleY','angleZ','confusion','confusionX','confusionY','confusionOffset','confusionOffsetX','confusionOffsetY',
					'dizzy','twirl','roll','bumpyAngle','bumpyAngleX','bumpyAngleY','bumpyAngleZ','rotateX','rotateY','rotateZ',
					'groupRotateX','groupRotateY','groupRotateZ','centerRotateX','centerRotateY','centerRotateZ','localRotateX','localRotateY','localRotateZ',
					'columnRotateX','columnRotateY','columnRotateZ','legacyRotateX','legacyRotateY','legacyRotateZ','legacyLocalRotateX','legacyLocalRotateY','legacyLocalRotateZ': 'rotation';
				case 'alpha','stealth','blink','hidden','sudden','dark','randomVanish','noteAlpha','holdAlpha','receptorAlpha','mineStealth': 'visibility';
				case 'receptorScroll','scrollAngleX','scrollAngleY','scrollAngleZ','curvedScrollX','curvedScrollY','curvedScrollZ',
					'cmod','mmod','xmod','alternate','split','cross','boost','brake','centered','centered2','downscroll','randomSpeed','expand','tanExpand','boomerang','xmode': 'scroll';
				case 'bounce','bounceX','bounceY','bounceZ','bumpy','bumpyX','bumpyY','bumpyTan','bumpyTanX','bumpyTanY','drunkTan','drunkTanY','drunkTanZ',
					'tipsyTan','tipsyTanX','tipsyTanZ','beat','beatY','beatZ','square','squareY','squareZ','spiralX','spiralY','spiralZ','zigzag','zigzagY','zigzagZ',
					'sawtooth','sawtoothY','sawtoothZ','wave','vibrate','vibrateX','vibrateY','vibrateZ','drugged','schmovinDrunk','schmovinTipsy',
					'paradiseDistortWiggle','drunkY','drunkZ','tipsyX','tipsyZ','pulse','pulseX','pulseY','pulseInner','pulseOuter','ellipse','digital','digitalY','digitalZ',
					'tanDigital','tanDigitalY','tanDigitalZ','tangent','sway','swayY','swayZ','wiggle': 'oscillation';
				default: 'other';
			}
		}

	public static function sharesHoldEdges(effect:MotionModifier):Bool {
		if (effect is ReverseEffect || effect is DrunkEffect || effect is TipsyEffect || effect is VisibilityEffect) return true;
		if (effect is ScrollingEffect) return cast(effect, ScrollingEffect).name != 'receptorScroll';
		if (effect is OscillationEffect) {
			var name = cast(effect, OscillationEffect).name;
			return !StringTools.startsWith(name, 'pulse') && name != 'paradiseDistortWiggle' && name != 'drugged';
		}
		if (effect is SpatialEffect || effect is ObjectEffect) {
			return switch (cast(effect, ChannelEffect).name) {
				case 'x','y','z','fieldX','fieldY','fieldZ','fieldDepth','worldX','worldY','worldZ',
					'worldViewX','worldViewY','worldViewZ','flip','invert','laneSpacing','opponentSwap',
					'middleScroll','paradiseFlip','paradiseInvert','noteX','noteY','noteZ','holdX','holdY','holdZ': true;
				default: false;
			}
		}
		return false;
	}

	public static function allowOnStraightHolds(effect:MotionModifier):Bool {
		if (effect is SplineEffect || effect is DrunkEffect || effect is TipsyEffect) return false;
		if (!(effect is ChannelEffect)) return true;
		var channel:ChannelEffect = cast effect;
		return switch (channel.name) {
			case 'columnRotateX','columnRotateY','columnRotateZ','tornado','tornadoY','tornadoZ','schmovinTornado','snapX','snapY','snapZ','xmode',
				'distanceScale','distanceScaleX','distanceScaleY','shrinkToMult','shrinkToLinear',
				'hallway','distant','incoming','space','perspectiveTilt','perspectiveSkew',
				'bumpyAngle','bumpyAngleX','bumpyAngleY','bumpyAngleZ': false;
			case 'pulse','pulseX','pulseY','pulseInner','pulseOuter','sway','swayY','swayZ','ellipse': true;
			default: !(effect is OscillationEffect);
		}
	}

	public static function install(session:MotionSession) {
		session.registerModifier('path', new PathEffect());
		for (shape in ['arrowShape','eyeShape','schmovinArrowShape'])
			session.registerModifier(shape, new ShapeEffect(shape));
		session.registerModifier('spline', new SplineEffect());
		session.registerModifier('reverse', new ReverseEffect());
		session.registerModifier('drunk', new DrunkEffect());
		session.registerModifier('tipsy', new TipsyEffect());
		for (name in ['laneSpacing','fieldScale','x','y','z','zoom','localZoom',
			'mini','stretch','squish','scale','scaleX','scaleY','tiny',
			'snapX','snapY','snapZ','flip','invert','skewX','skewY',
			'opponentSwap','tinyX','tinyY','tinyZ','fieldSkewX','fieldSkewY','fieldX',
			'worldX','worldViewX','fieldY','worldY','worldViewY','fieldZ','worldZ',
			'fieldDepth','worldViewZ','asymptote','distanceScale','distanceScaleX','distanceScaleY',
			'shrinkToMult','shrinkToLinear','localMini','middleScroll','paradiseFlip','paradiseInvert'])
			session.registerModifier(name, new SpatialEffect(name));
		session.registerModifier('paradiseColumnSwap', new SpatialEffect('paradiseColumnSwap'));
		for (name in ['angleX','angleY','angleZ','confusion','confusionX','confusionY','confusionOffset',
			'confusionOffsetX','confusionOffsetY','dizzy','twirl','roll','worldScaleX','worldScaleY',
			'worldScaleZ','fieldRotateX','fieldRotateY','fieldRotateZ','worldViewPitch','fieldRoll','fieldPitch',
			'fieldYaw','fieldScaleX','fieldScaleY','worldPitch','worldYaw','worldRoll','rotateX',
			'rotateY','rotateZ','groupRotateX','groupRotateY','groupRotateZ','centerRotateX','centerRotateY',
			'centerRotateZ','localRotateX','localRotateY','localRotateZ','columnRotateX','columnRotateY','columnRotateZ','bumpyAngle','bumpyAngleX','bumpyAngleY','bumpyAngleZ'])
			session.registerModifier(name, new RotationEffect(name));
		for (name in ['legacyRotateX','legacyRotateY','legacyRotateZ','legacyLocalRotateX','legacyLocalRotateY','legacyLocalRotateZ'])
			session.registerModifier(name, new RotationEffect(name));
		for (name in ['bumpy','bumpyX','bumpyY','bounce','bounceX','bounceY','bounceZ',
			'bumpyTan','bumpyTanX','bumpyTanY','drunkTan','beat','beatY','beatZ',
			'square','squareY','squareZ','spiralX','spiralY','spiralZ','zigzag',
			'sawtooth','sawtoothY','sawtoothZ','wave','vibrate','drunkY','drunkZ',
			'tipsyX','tipsyZ','pulse','pulseX','pulseY','pulseInner','pulseOuter',
			'ellipse','digital','tangent','sway','wiggle','swayY','swayZ','vibrateX','vibrateY','vibrateZ',
			'drunkTanY','drunkTanZ','tipsyTan','tipsyTanX','tipsyTanZ','zigzagY','zigzagZ',
			'digitalY','digitalZ','tanDigital','tanDigitalY','tanDigitalZ','drugged',
			'schmovinDrunk','schmovinTipsy','paradiseDistortWiggle'])
			session.registerModifier(name, new OscillationEffect(name));
		for (name in ['cmod','mmod','xmod','alternate','split','cross','boost',
			'brake','centered2','centered','expand','boomerang','receptorScroll','scrollAngleX',
			'scrollAngleY','scrollAngleZ','curvedScrollX','curvedScrollY','curvedScrollZ','downscroll','randomSpeed','tanExpand','xmode'])
			session.registerModifier(name, new ScrollingEffect(name));
		for (name in ['alpha','stealth','blink','hidden','sudden','dark','randomVanish'])
			session.registerModifier(name, new VisibilityEffect(name));
		for (name in ['cubicX','cubicY','cubicZ','attenuate','carousel','tornado','spiralaxis',
			'radionic','parabola','spiral','parabolaY','parabolaZ','attenuateY','attenuateZ',
			'tornadoY','tornadoZ','counterClockWise','infinite','schmovinTornado'])
			session.registerModifier(name, new TrajectoryEffect(name));
		for (name in ['hallway','distant','incoming','space','perspectiveTilt','perspectiveSkew'])
			session.registerModifier(name, new PerspectiveEffect(name));
		for (target in ['note','hold','receptor']) {
			for (suffix in ['X','Y','Z','AngleX','AngleY','AngleZ','Scale','ScaleX','ScaleY'])
				session.registerModifier(target + suffix, new ObjectEffect(target, suffix));
		}
		for (name in ['asymptoteOffset','asymptoteScale','distanceScaleRange','distanceScaleMin','distanceScaleMax',
			'shrinkToMin','shrinkToMax','middleScrollAlpha','boomerangHeight','swaySpeed','swayOffset','swayLanePhase','swayPeriod',
			'vibrateFrequency','vibrateSpeed','randomVanishStart','randomVanishEnd','spiralDist','schmovinArrowShapeOffset',
			'paradiseDistortWigglePeriod','paradiseDistortWiggleScratch','straightHolds','longHolds','shortHolds',
			'holdRotateX','holdRotateY','holdRotateZ',
			'drunkSpeed','drunkSize','drunkPeriod','tipsySpeed','tipsySize','tipsyPeriod','beatSpeed','beatMult',
			'bumpyPeriod','bumpyOffset','wavePeriod','bounceSpeed','bounceOffset','snapXInterval','snapYInterval','snapZInterval',
			'blinkSpeed','blinkOffset','blinkDuty','drunkTanPeriod','drunkTanSpeed','drunkTanOffset','carouselSpeed','carouselStart','carouselEnd',
			'worldOriginX','worldOriginY','worldOriginZ','fieldOriginX','fieldOriginY','fieldOriginZ','scrollStopStart','scrollStopLength','scrollSlowStart','scrollSlowLength','scrollSlowRate','receptorScrollStart','spawnTime','orient','noteAlpha','holdAlpha','receptorAlpha','tornadoPeriod','hiddenOffset','suddenOffset','pathBound','pathTimeScale','pathMode','pathLocal','pathPreserveOffsets','pathCenter','pathCenterY','pathLaneCenter',
			'arrowPathAlpha','arrowPathThickness','pathCameraFollow','pathCameraFreezeX','pathCameraFreezeY','pathCameraFreezeZ','dizzyHolds',
			'holdGirth','attenuateXOffset','noteSkewX','noteSkewY','perspective','mineStealth','reverseOffset','unboundedReverse','beatOffset','drunkOffset','tipsyOffset','pathX','pathY','pathZ',
			'pathPhase','bumpyYOffset','bumpyYMult','bumpyZMult','tornadoSize','tornadoOffset','waveSize','waveOffset',
			'glow','alphaGlow','noteAlphaGlow','holdAlphaGlow','receptorAlphaGlow','stealthGlow','darkGlow','hiddenGlow','suddenGlow','mineStealthGlow','blinkGlow',
			'pulseSpeed','pulseOffset','pulseMin','pulseMax','pulsePeriod','pulsePathOffset','ellipseRadiusX','ellipseRadiusY','ellipsePhase','ellipseMode','ellipseSpeed',
			'pathRelative','pathDriveSpeed','tangentLimit','curvedScrollPeriod','sawtoothPeriod','sawtoothOffset','sawtoothYPeriod','sawtoothYOffset','sawtoothZPeriod','sawtoothZOffset','bumpyXMult','bumpyXOffset','bumpyXPeriod','bumpyYPeriod','arrowPathBoundary','arrowPathTail','dizzySpeed','twirlSpeed','rollSpeed','bumpyTanOffset','bumpyTanPeriod','bumpyTanXOffset','bumpyTanXPeriod','bumpyTanYOffset','bumpyTanYPeriod','cosecant','beatYMult','beatZMult','beatYOffset','beatZOffset','beatYSpeed','beatZSpeed','hiddenStart','hiddenEnd','suddenStart','suddenEnd'])
			session.registerParameter(name);
		session.registerParameter('disableMines');
		session.registerParameter('noHolds');
		for (series in ['expand','tanExpand']) {
			for (suffix in ['Speed','Period','Min','Max','Offset']) session.registerParameter(series + suffix);
		}
		for (series in ['digital','digitalY','digitalZ','tanDigital','tanDigitalY','tanDigitalZ']) {
			for (suffix in ['Steps','Period','Offset']) session.registerParameter(series + suffix);
		}
		for (series in ['drunkTanY','drunkTanZ','tipsyTan','tipsyTanX','tipsyTanZ']) {
			for (suffix in ['Speed','Period','Offset']) session.registerParameter(series + suffix);
		}
		for (series in ['bumpyAngle','bumpyAngleX','bumpyAngleY','bumpyAngleZ']) {
			for (suffix in ['Mult','Period','Offset']) session.registerParameter(series + suffix);
		}
		for (axis in ['X','Y','Z']) {
			for (suffix in ['Speed','Offset','Period']) session.registerParameter('drunk' + axis + suffix);
			for (suffix in ['Speed','Offset']) session.registerParameter('tipsy' + axis + suffix);
			session.registerParameter('cubic' + axis + 'Offset');
			session.registerParameter('attenuate' + axis + 'Offset');
			session.registerParameter('parabola' + (axis == 'X' ? '' : axis) + 'Offset');
			for (series in ['zigzag','tornado']) {
				var key = series + (axis == 'X' ? '' : axis);
				session.registerParameter(key + 'Period');
				session.registerParameter(key + 'Offset');
			}
			for (suffix in ['Period','Speed','Offset','Spacing']) session.registerParameter('spiral' + axis + suffix);
			var square = axis == 'X' ? 'square' : 'square' + axis;
			session.registerParameter(square + 'Period');
			session.registerParameter(square + 'Offset');
		}
	}

	public static function priority(name:String):Int {
		return switch (name) {
			case 'cmod': -6;
			case 'mmod': -5;
			case 'boomerang': -4;
			case 'expand','tanExpand': -3;
			case 'xmod': -2;
			case 'randomSpeed': -2;
			case 'downscroll','reverse','alternate','split','cross': -1;
			case 'angleZ','confusion','confusionOffset','dizzy','noteAngleZ','holdAngleZ','receptorAngleZ','bumpyAngle','bumpyAngleZ': 1;
			case 'angleY','confusionY','confusionOffsetY','twirl','noteAngleY','holdAngleY','receptorAngleY','bumpyAngleY': 2;
			case 'angleX','confusionX','confusionOffsetX','roll','noteAngleX','holdAngleX','receptorAngleX','bumpyAngleX': 3;
			case 'scrollAngleX','scrollAngleY','scrollAngleZ','curvedScrollX','curvedScrollY','curvedScrollZ': 1;
			case 'path','spline','arrowShape','eyeShape','schmovinArrowShape': 2;
			case 'radionic','receptorScroll': 4;
			case 'carousel','snapX','snapY','snapZ': 6;
			case 'zoom','localZoom','localMini': 8;
			case 'rotateX','rotateY','rotateZ','groupRotateX','groupRotateY','groupRotateZ',
				'centerRotateX','centerRotateY','centerRotateZ','localRotateX','localRotateY','localRotateZ','columnRotateX','columnRotateY','columnRotateZ': 9;
			case 'fieldScaleX','fieldScaleY','fieldScale': 9;
			case 'fieldRoll','fieldRotateZ': 10;
			case 'fieldYaw','fieldRotateY': 11;
			case 'fieldPitch','fieldRotateX': 12;
			case 'fieldX','fieldY','fieldZ','fieldDepth': 13;
			case 'worldScaleX','worldScaleY','worldScaleZ': 13;
			case 'worldRoll': 14;
			case 'worldYaw': 15;
			case 'worldPitch','worldViewPitch': 16;
			case 'worldX','worldY','worldZ','worldViewX','worldViewY','worldViewZ': 17;
			default: 0;
		}
	}

	public static function defaultValue(name:String):Float {
		return switch (name) {
			case 'drunkSize','tipsySize','tipsyPeriod','beatSpeed','beatYSpeed','beatZSpeed',
				'perspective','wavePeriod','pathTimeScale','holdGirth','bumpyYMult','bumpyZMult','tornadoSize','waveSize','bumpyXMult': 1;
			case 'pulseSpeed','ellipseSpeed','boomerangHeight','swaySpeed','vibrateSpeed',
				'bumpyAngleMult','bumpyAngleXMult','bumpyAngleYMult','bumpyAngleZMult',
				'digitalSteps','digitalYSteps','digitalZSteps','tanDigitalSteps','tanDigitalYSteps','tanDigitalZSteps': 1;
			case 'distanceScaleRange': 640;
			case 'distanceScaleMin': 0.05;
			case 'distanceScaleMax','swayPeriod': 4;
			case 'shrinkToMin': 0.01;
			case 'shrinkToMax': 8;
			case 'middleScrollAlpha': 0.35;
			case 'randomVanishStart': 80;
			case 'randomVanishEnd': 160;
			case 'vibrateFrequency': 30;
			case 'expandPeriod','tanExpandPeriod': 3;
			case 'expandMin','tanExpandMin': 0.75;
			case 'expandMax','tanExpandMax': 1.75;
			case 'pulseMin': 0.75;
			case 'pulseMax': 1.25;
			case 'noteAlpha','holdAlpha','receptorAlpha','carouselSpeed','scrollSlowRate','receptorScrollStart','dizzyHolds': 1;
			case 'pathCameraFreezeX','pathCameraFreezeY','pathCameraFreezeZ': -1;
			case 'snapXInterval','snapYInterval','snapZInterval': 64;
			case 'arrowPathThickness': 2;
			case 'arrowPathTail': 64;
			case 'arrowPathBoundary': 0;
			case 'blinkSpeed': 10;
			case 'blinkDuty': 0.5;
			case 'tangentLimit': 4;
			case 'hiddenStart','suddenStart': 5;
			case 'hiddenEnd','suddenEnd': 3;
			case 'pathBound': 1000;
			default: 0;
		}
	}
}
