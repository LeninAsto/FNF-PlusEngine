package modchart.pmr.modifiers.rotation;

import modchart.pmr.modifiers.ChannelEffect;
import modchart.pmr.modifiers.MotionModifier.MotionSample;

class RotationEffect extends ChannelEffect {
	override public function apply(sample:MotionSample, value:Float, songTime:Float) {
		var x = sample.localX == null ? 0 : sample.localX;
		var y = sample.localY == null ? 0 : sample.localY;
		var view = sample.view;
		var line = sample.line;
		switch (name) {
			case 'angleX','angleY','angleZ','confusion','confusionX','confusionY','confusionOffset','confusionOffsetX','confusionOffsetY':
				var axis = StringTools.endsWith(name,'X') ? 'X' : StringTools.endsWith(name,'Y') ? 'Y' : 'Z';
				ChannelEffect.rotateLocal(sample, value, axis);
			case 'bumpyAngle','bumpyAngleX','bumpyAngleY','bumpyAngleZ':
				var mult = view.parameter(name + 'Mult',line,1,sample.lane);
				var period = view.parameter(name + 'Period',line,0,sample.lane);
				var offset = view.parameter(name + 'Offset',line,0,sample.lane);
				var speed = sample.pixelsPerMs == null ? 0.45 : sample.pixelsPerMs;
				var divisor = 1 + period * mult;
				if (Math.abs(divisor) < 0.0001 || Math.abs(speed * mult) < 0.0001) return;
				var phase = (sample.timeDistance * 0.01 + 100 * offset / (24 * divisor)) * 2 / (speed * mult);
				var angle = Math.sin(phase) * 20 * (sample.laneCount == null ? 4 : sample.laneCount) * value;
				ChannelEffect.rotateLocal(sample,angle,name == 'bumpyAngleX' ? 'X' : name == 'bumpyAngleY' ? 'Y' : 'Z');
			case 'dizzy','twirl','roll':
				var degrees = sample.timeDistance * 0.1 * value * (1 + view.parameter(name + 'Speed',line,0,sample.lane));
				if (sample.sustain) degrees *= view.parameter('dizzyHolds',line,1,sample.lane);
				ChannelEffect.rotateLocal(sample, degrees, name == 'dizzy' ? 'Z' : name == 'twirl' ? 'Y' : 'X');
			case 'worldScaleX','worldScaleY','worldScaleZ','fieldRotateX','fieldRotateY','fieldRotateZ','worldViewPitch','fieldRoll','fieldPitch','fieldYaw','fieldScaleX','fieldScaleY','worldPitch','worldYaw','worldRoll',
				'rotateX','rotateY','rotateZ','groupRotateX','groupRotateY','groupRotateZ',
				'centerRotateX','centerRotateY','centerRotateZ','localRotateX','localRotateY','localRotateZ','columnRotateX','columnRotateY','columnRotateZ',
				'legacyRotateX','legacyRotateY','legacyRotateZ','legacyLocalRotateX','legacyLocalRotateY','legacyLocalRotateZ':
				var groupPivot = StringTools.startsWith(name,'groupRotate');
				var legacy = StringTools.startsWith(name,'legacy');
				var positionOnly = name.indexOf('field') != 0 && name.indexOf('world') != 0 && !legacy;
				var originX = sample.laneCenterX == null ? view.pivotX : sample.laneCenterX;
				var originY = groupPivot && sample.laneCenterY != null ? sample.laneCenterY : view.pivotY;
				var originZ = 0.0;
				if (name == 'legacyRotateZ' && value == 0 && view.parameter('wiggle',line,0,sample.lane) == 0) return;
				if (StringTools.startsWith(name,'legacyRotate')) {
					originY = view.camera.centerY;
				} else if (StringTools.startsWith(name,'legacyLocalRotate')) {
					originY = sample.laneCenterY == null ? view.camera.centerY : sample.laneCenterY;
				} else if (StringTools.startsWith(name,'localRotate') || StringTools.startsWith(name,'columnRotate')) {
					if (sample.receptorX != null) originX = sample.receptorX;
					if (StringTools.startsWith(name,'localRotate') && sample.receptorY != null) originY = sample.receptorY;
				} else if (name.indexOf('world') == 0) {
					originX = view.camera.centerX + view.parameter('worldOriginX',line);
					originY = view.camera.centerY + view.parameter('worldOriginY',line);
					originZ = view.parameter('worldOriginZ',line);
				} else if (!positionOnly) {
					originX = view.origin('fieldOriginX', line, view.customPivot ? view.pivotX : originX);
					originY = view.origin('fieldOriginY', line, originY);
					originZ = view.origin('fieldOriginZ', line, 0);
				} else if (name.indexOf('centerRotate') == 0) {
					originX = view.camera.centerX;
					originY = view.camera.centerY;
				}
				var dx = sample.x - originX;
				var dy = sample.y - originY;
				var dz = sample.z - originZ;
				if (positionOnly) {
					dx -= x;
					if (!sample.sustain) dy -= y;
					if (sample.localZ != null) dz -= sample.localZ;
				}
				var angle = value * Math.PI / 180;
				if (name == 'legacyRotateZ')
					angle += Math.sin(sample.beat) * 0.2 * view.parameter('wiggle',line,0,sample.lane) * Math.PI / 180;
				var c = Math.cos(angle), s = Math.sin(angle);
				switch (name) {
					case 'fieldRotateZ','fieldRoll','worldRoll','rotateZ','groupRotateZ','centerRotateZ','localRotateZ','columnRotateZ','legacyRotateZ','legacyLocalRotateZ':
						sample.x += (c - 1) * dx - s * dy;
						sample.y += s * dx + (c - 1) * dy;
					case 'fieldRotateX','fieldPitch','worldPitch','worldViewPitch','rotateX','groupRotateX','centerRotateX','localRotateX','columnRotateX','legacyRotateX','legacyLocalRotateX':
						sample.y += (c - 1) * dy - s * dz;
						sample.z += s * dy + (c - 1) * dz;
					case 'fieldRotateY','fieldYaw','worldYaw','rotateY','groupRotateY','centerRotateY','localRotateY','columnRotateY','legacyRotateY','legacyLocalRotateY':
						sample.x += (c - 1) * dx + s * dz;
						sample.z += (c - 1) * dz - s * dx;
					case 'fieldScaleX','worldScaleX': sample.x += dx * (value - 1);
					case 'fieldScaleY','worldScaleY': sample.y += dy * (value - 1);
					case 'worldScaleZ': sample.z += dz * (value - 1);
				}
		}
	}
}
