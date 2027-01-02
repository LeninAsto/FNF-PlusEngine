package modchart.pmr.modifiers.spatial;

import modchart.pmr.modifiers.ChannelEffect;
import modchart.pmr.modifiers.MotionModifier.MotionSample;

class SpatialEffect extends ChannelEffect {
	override public function apply(sample:MotionSample, value:Float, songTime:Float) {
		var x = sample.localX == null ? 0 : sample.localX;
		var y = sample.localY == null ? 0 : sample.localY;
		var view = sample.view;
		var line = sample.line;
		var distance = sample.effectDistance;
		var size = sample.arrowSize == null ? 112.0 : sample.arrowSize;
		var height = view.camera.centerY > 0 ? view.camera.centerY * 2 : 720;
		switch (name) {
			case 'middleScroll':
				var side = sample.player;
				if (side != 0 && side != 1) return;
				var delta = value - (view.initialMiddleScroll ? 1 : 0);
				var shift = side == 1 ? -320 : -10 + (sample.lane > 1 ? view.camera.centerX + 25 : 0);
				sample.x += shift * delta;
				if (side == 0) {
					var alpha = view.parameter('middleScrollAlpha', line, 0.35, sample.lane);
					sample.opacity *= (1 + (alpha - 1) * Math.max(0, Math.min(1,value))) / (view.initialMiddleScroll ? 0.35 : 1);
				}
			case 'paradiseFlip','paradiseInvert': {}
			case 'paradiseColumnSwap':
				var lane = sample.lane % 4;
				var invert = view.parameter('paradiseInvert',line,0,sample.lane);
				var flip = view.parameter('paradiseFlip',line,0,sample.lane);
				if (invert == 0 && flip == 0) return;
				sample.x += size * (lane % 2 == 0 ? 1 : -1) * invert;
				sample.x -= size * (lane - 1.5) * flip * 2;
			case 'asymptote':
				var scale = Math.max(0.05, 1 + view.parameter('asymptoteScale',line,0,sample.lane));
				var offset = view.parameter('asymptoteOffset',line,0,sample.lane) * height;
				var ratio = Math.abs(sample.timeDistance + offset) / (height * scale);
				var anchor = sample.receptorX == null ? view.camera.centerX : sample.receptorX;
				sample.x -= (sample.x - x - anchor) * value / (1 + ratio);
			case 'distanceScale','distanceScaleX','distanceScaleY':
				var range = Math.max(1, Math.abs(view.parameter('distanceScaleRange',line,640,sample.lane)));
				var min = view.parameter('distanceScaleMin',line,0.05,sample.lane);
				var max = Math.max(min, view.parameter('distanceScaleMax',line,4,sample.lane));
				var factor = Math.max(min, Math.min(max, 1 + Math.abs(sample.timeDistance) / range * value));
				ChannelEffect.scaleLocal(sample, name == 'distanceScaleY' ? 1 : factor, name == 'distanceScaleX' ? 1 : factor);
			case 'shrinkToMult','shrinkToLinear':
				if (sample.timeDistance < 0) return;
				var min = view.parameter('shrinkToMin',line,0.01,sample.lane);
				var max = Math.max(min, view.parameter('shrinkToMax',line,8,sample.lane));
				var factor = name == 'shrinkToMult' ? 1 / Math.max(0.0001, 1 + sample.timeDistance * value / 100)
					: 1 + sample.timeDistance * 0.5 * value / size;
				factor = Math.max(min, Math.min(max, factor));
				ChannelEffect.scaleLocal(sample, factor, factor);
			case 'laneSpacing': sample.x += sample.laneOffset * (value - 1);
			case 'fieldScale':
				var centerX = sample.laneCenterX == null ? view.pivotX : sample.laneCenterX;
				sample.x += (sample.x - view.origin('fieldOriginX',line,centerX)) * (value - 1);
				sample.y += (sample.y - view.origin('fieldOriginY',line,view.pivotY)) * (value - 1);
			case 'x': sample.x += value;
			case 'y': sample.y += value;
			case 'z': sample.z += value;
			case 'zoom','localZoom','localMini':
				var factor = 1 + (name == 'localMini' ? value : -value) * 0.5;
				var originX = name != 'zoom' && sample.laneCenterX != null ? sample.laneCenterX : view.camera.centerX;
				var originY = view.camera.centerY;
				sample.x = originX + (sample.x - originX) * factor;
				sample.y = originY + (sample.y - originY) * factor;
				sample.z *= factor;
				sample.localX = x * factor;
				sample.localY = y * factor;
				if (sample.localZ != null) sample.localZ *= factor;
			case 'mini','stretch','squish':
				var sx = name == 'squish' ? 1 + value : 1 - value * 0.5;
				var sy = name == 'stretch' ? 1 + value : name == 'squish' && sx != 0 ? 1 / sx : 1 - value * 0.5;
				sample.x += x * (sx - 1);
				sample.y += y * (sy - 1);
				sample.localX = x * sx;
				sample.localY = y * sy;
			case 'scale','scaleX','scaleY':
				var factor = value;
				if (name != 'scaleY') {
					sample.x += x * (factor - 1);
					sample.localX = x * factor;
				}
				if (name != 'scaleX') {
					sample.y += y * (factor - 1);
					sample.localY = y * factor;
				}
			case 'tiny':
				ChannelEffect.scaleLocal(sample, 1 - value * 0.5, 1 - value * 0.5);
			case 'snapX','snapY','snapZ':
				var interval = view.parameter(name + 'Interval',line,64,sample.lane);
				if (interval > 0) {
					if (name == 'snapX') sample.x += snap(sample.x - x, interval) * value;
					else if (name == 'snapY') sample.y += snap(sample.y - y, interval) * value;
					else sample.z += snap(sample.z, interval) * value;
				}
			case 'flip': sample.x += sample.flipOffset * value;
			case 'invert':
				var flip = view.parameter('flip',line,0,sample.lane);
				var pair = sample.flippedPairOffset == null ? -sample.invertOffset : sample.flippedPairOffset;
				sample.x += (sample.invertOffset + (pair - sample.invertOffset) * flip) * value;
			case 'skewX':
				var shift = y * Math.tan(value * Math.PI / 180);
				sample.x += shift;
				sample.localX = x + shift;
			case 'skewY':
				var shift = x * Math.tan(value * Math.PI / 180);
				sample.y += shift;
				sample.localY = y + shift;
			case 'opponentSwap': sample.x += sample.swapOffset * value;
			case 'tinyX': ChannelEffect.scaleLocal(sample, 1 - value * 0.5, 1);
			case 'tinyY': ChannelEffect.scaleLocal(sample, 1, 1 - value * 0.5);
			case 'tinyZ': sample.z += 128 * value;
			case 'fieldSkewX','fieldSkewY':
				var shear = Math.tan(value * Math.PI / 180);
				if (name == 'fieldSkewX') sample.x += (sample.y - view.pivotY) * shear;
				else sample.y += (sample.x - (sample.laneCenterX == null ? view.pivotX : sample.laneCenterX)) * shear;
			case 'fieldX','worldX','worldViewX': sample.x += value;
			case 'fieldY','worldY','worldViewY': sample.y += value;
			case 'fieldZ','worldZ','fieldDepth','worldViewZ': sample.z += value;
		}
	}
	static inline function snap(position:Float, interval:Float):Float {
		return Math.round(position / interval) * interval - position;
	}
}
