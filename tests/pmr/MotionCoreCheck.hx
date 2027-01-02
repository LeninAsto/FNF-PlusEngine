import modchart.pmr.MotionSession;
import modchart.pmr.timeline.Timeline;

class MotionCoreCheck {
	static function close(actual:Float, expected:Float):Void {
		if (Math.abs(actual - expected) > 0.00001) throw 'Expected $expected, got $actual';
	}

	static function check(value:Bool):Void {
		if (!value) throw 'PMR check failed';
	}

	static function main():Void {
		check(new MotionSession().holdSubdivisions == 4);
		var timeline = new Timeline();
		check(timeline.add('x', 0, 4, 100, 'linear'));
		check(timeline.add('x', 2, 2, 0, 'linear'));
		close(timeline.value('x', 3), 25);
		close(timeline.value('x', 1), 25);
		check(timeline.add('x', 2, 0, 80, 'linear'));
		close(timeline.value('x', 2), 80);
		check(timeline.add('x', -2, 0, 20, 'linear'));
		close(timeline.value('x', -1), 20);
		close(timeline.value('x', 1), 40);
		check(!timeline.add('x', 1, -1, 0, 'linear'));
		check(!timeline.add('x', 1, 1, Math.NaN, 'linear'));
		check(!timeline.add('x', 1, 1, 0, 'unknown'));
		timeline.remove('x');
		close(timeline.value('x', 4), 0);

		var session = new MotionSession();
		check(session.createView('mirror', 'player', 1));
		check(!session.createView('duplicate', 'player', 1));
		check(session.schedule('drunk', 'mirror', 0, 4, 1));
		session.update(1000, 2);
		close(session.views.get('mirror').values.get('drunk'), 0.5);
		close(session.views.get('main').values.get('drunk'), 0);
		session.update(0, -1);
		close(session.views.get('mirror').values.get('drunk'), 0);
		check(session.removeView('mirror'));
		check(session.createView('mirror', 'player', 1));
		session.update(1000, 2);
		close(session.views.get('mirror').values.get('drunk'), 0);
		session.dispose();
		session.dispose();
		check(!session.createView('new', 'player', 2));

		var scene = new MotionSession();
		check(scene.createField('echo', ['player', 'extra'], 1));
		var echo = scene.views.get('echo');
		check(!echo.accepts('opponent'));
		check(scene.scene.create('group', 'world'));
		var group = scene.scene.nodes.get('group');
		check(echo.attach(group));
		check(!group.attach(echo));
		group.x = 10;
		echo.lane('extra', 6).x = 5;
		echo.roll = 90;
		check(scene.schedule('scale','echo',0,4,3));
		scene.update(1000,2);
		var point = new modchart.pmr.math.MotionVector3();
		var sample = {line:'extra',lane:6,x:5.,y:0.,z:0.,receptor:true,sustain:false,distance:0.};
		close(scene.evaluate(echo,sample,point),1);
		close(point.x,10);
		close(point.y,20);
		echo.paused = true;
		scene.update(2000,4);
		close(echo.scale,2);
		close(scene.beat,4);
		scene.update(0,0,true);
		close(echo.scale,1);
		check(scene.addLayer('echo','lanePulse','tipsy',1,'add',1,6,'receptor'));
		check(scene.schedule('lanePulse','echo',0,0,1));
		scene.update(0,0);
		scene.evaluate(echo,sample,point);
		close(point.x,10 - 112 * 0.4 * Math.cos(6 * 1.8));
		var clip = new modchart.pmr.rendering.Clipping();
		var quad = [for (i in 0...4) new modchart.pmr.rendering.Clipping.Vertex()];
		quad[0].z = -2;
		quad[0].u = 1;
		var polygon = clip.nearPlane(quad,-1);
		check(polygon.length == 5);
		close(polygon[0].u,0.5);
		var camera = new modchart.pmr.views.CameraRig();
		camera.resize(1280,720);
		check(camera.project(new modchart.pmr.math.MotionVector3(840,360,camera.focalLength),point));
		close(point.x,740);

		var chart = new MotionSession();
		check(!chart.requested);
		check(!chart.schedule('unknown','main',0,0,1));
		check(!chart.requested);
		var main = chart.views.get('main');
		var effect = chart.effect(main,'reverse');
		check(chart.change(main,effect,'player',4,4,1,false,false,null));
		check(chart.requested);
		check(chart.change(main,effect,'player',6,2,-0.25,true,false,null));
		chart.update(3000,6);
		close(chart.read(main,effect,'player',6),0.5);
		close(chart.read(main,effect,'opponent',6),0);
		close(chart.read(main,effect,'player',8),0.25);
		check(chart.change(main,effect,'player',6,0,0.8,false,true,null));
		close(chart.read(main,effect,'player',6),0.8);
		check(chart.change(main,effect,'player',9,0,0,false,false,null));
		close(chart.read(main,effect,'player',9),0);
		chart.update(1000,2,true);
		close(chart.read(main,effect,'player',6),0.5);
		close(chart.read(main,chart.effect(main,'xmod'),'player',0),1);
		var split = chart.effect(main,'split');
		check(chart.change(main,split,'player',0,0,1,false,false,null));
		chart.update(1000,2);
		var tap = {line:'player',lane:3,laneCount:4,x:0.,y:100.,z:0.,distance:100.,receptor:false,sustain:false};
		chart.evaluate(main,tap,point);
		close(point.y,-100);

		main.roll = 90;
		main.prepare();
		var hold = {line:'player',lane:3,laneCount:4,x:0.,y:4.,z:0.,distance:4.,receptor:false,sustain:true};
		chart.evaluate(main,hold,point,true);
		close(point.x,0);
		close(point.y,-4);
		hold.y = 4;
		hold.distance = 4;
		chart.evaluate(main,hold,point);
		close(point.x,4);
		close(point.y,0);

		var tilted = new MotionSession();
		var field = tilted.views.get('main');
		field.resize(1280,720);
		check(tilted.schedule('fieldPitch','main',0,0,30));
		check(tilted.schedule('zoom','main',0,0,-2));
		check(tilted.schedule('zoom','main',0,6,0));
		tilted.update(0,0);
		var vertex = {line:'player',lane:0,x:650.,y:460.,z:0.,localX:10.,localY:0.,distance:100.,receptor:false,sustain:false};
		tilted.evaluate(field,vertex,point);
		close(point.x,660);
		close(point.y,360 + 200 * Math.cos(Math.PI / 6));
		close(point.z,100);
		tilted.update(3000,6);
		vertex.x = 650;
		vertex.y = 460;
		vertex.z = 0;
		vertex.localX = 10;
		tilted.evaluate(field,vertex,point);
		close(point.x,650);
		check(field.camera.project(point,point));
		close(point.z,field.camera.focalLength / (field.camera.focalLength + 50));

		var cameraTest = new MotionSession();
		var cameraView = cameraTest.views.get('main');
		cameraView.resize(1280,720);
		check(cameraTest.schedule('zoom','main',0,0,1));
		check(cameraTest.schedule('fieldZ','main',0,0,30));
		cameraTest.update(0,0);
		for (x in [400.,496.]) {
			var arrow = {line:'player',lane:0,x:x,y:160.,z:80.,distance:0.,receptor:true,sustain:false};
			cameraTest.evaluate(cameraView,arrow,point);
			close(point.x,640 + (x - 640) * 0.5);
			close(point.y,260);
			close(point.z,70);
		}

		var scroll = new MotionSession();
		var view = scroll.views.get('main');
		view.resize(1280,720);
		check(scroll.schedule('xmod','main',0,0,0.25));
		check(scroll.schedule('reverse','main',0,0,1));
		check(scroll.schedule('groupRotateY','main',0,0,180));
		scroll.update(0,0);
		for (sign in [1.,-1.]) {
			var base = sign > 0 ? 106. : 626.;
			var receptor = new modchart.pmr.core.ReceptorSnapshot('player',0,800,base - 56,112,112,1);
			receptor.scrollSign = sign;
			var segment = new modchart.pmr.core.NoteSnapshot(null);
			segment.capture(receptor,0,-22.5 * sign,800,base,true,true,1);
			segment.setSpan(100,1,true);
			close(segment.span,45 * sign);
			close(segment.trim,0.5);
			segment.setSpan(100,4,false,32);
			check(segment.sustainEnd);
			close(segment.span,32 * sign);
			close(segment.stepTime,32 / 1.8);
			for (distance in [0.,45.]) {
				var note = {line:'player',lane:0,x:856.,y:base + sign * distance,z:0.,distance:sign * distance,
					receptor:distance == 0,sustain:distance != 0,laneCenterX:1024.,laneCenterY:366.,
					reverseTravel:520 * sign,scrollSign:sign};
				scroll.evaluate(view,note,point);
				close(point.x,1192);
				close(point.y,base + sign * (520 - distance * 0.25));
			}
			for (edge in [0.,32.]) {
				var cap = {line:'player',lane:0,x:856.,y:base + sign * (45 + edge),z:0.,distance:45 * sign,
					receptor:false,sustain:true,sustainEnd:true,localY:sign * edge,reverseTravel:520 * sign,
					scrollSign:sign,laneCenterX:1024.,laneCenterY:366.};
				scroll.evaluate(view,cap,point);
				close(point.y,base + sign * (520 - 45 * 0.25 - edge));
			}
		}

		var curve = new MotionSession();
		var lanes = curve.views.get('main');
		lanes.resize(1280,720);
		check(curve.schedule('attenuate','main',0,0,1));
		check(curve.schedule('fieldPitch','main',1,0,90));
		curve.update(0,0);
		for (distance in [0.,96.,192.,-192.]) {
			var arrow = {line:'player',lane:0,x:256.,y:106. + distance,z:0.,distance:distance,
				receptor:false,sustain:false,receptorX:400.,laneCenterX:400.,laneCenterY:366.};
			curve.evaluate(lanes,arrow,point);
			close(point.x,256 - 144 * Math.max(0,distance) / 720);
		}
		curve.update(500,1);
		var target = {line:'player',lane:0,x:256.,y:106.,z:0.,distance:0.,receptor:true,sustain:false,
			laneCenterX:400.,laneCenterY:366.};
		curve.evaluate(lanes,target,point);
		close(point.y,360);
		close(point.z,-254);
		check(curve.schedule('fieldPitch','main',2,0,0));
		check(curve.schedule('groupRotateX','main',2,0,90));
		check(curve.schedule('attenuate','main',2,0,0));
		check(curve.schedule('cubicX','main',2,0,1));
		curve.update(1000,2);
		var normal = {line:'player',lane:0,x:256.,y:116.,z:0.,localY:10.,distance:0.,receptor:true,sustain:false,
			laneCenterX:400.,laneCenterY:106.};
		curve.evaluate(lanes,normal,point);
		close(point.y,116);
		close(point.z,0);
		for (distance in [-192.,192.]) {
			var arrow = {line:'player',lane:1,x:400.,y:366. + distance,z:0.,distance:distance,
				receptor:false,sustain:false,laneCenterX:400.,laneCenterY:366.};
			curve.evaluate(lanes,arrow,point);
			close(point.x,400 + 112 * Math.pow(distance / 720,3));
		}

		var pack = new MotionSession();
		var stage = pack.views.get('main');
		stage.resize(1280,720);
		check(pack.schedule('bounceY','main',0,0,0.5));
		check(pack.schedule('bounceZ','main',0,0,0.25));
		check(pack.schedule('mini','main',0,0,1));
		pack.update(250,0.5);
		var bounce = {line:'player',lane:0,x:500.,y:120.,z:0.,distance:0.,receptor:true,sustain:false,localX:16.,arrowSize:112.};
		pack.evaluate(stage,bounce,point);
		close(point.x,492);
		close(point.y,176);
		close(point.z,28);
		check(pack.schedule('scrollAngleX','main',1,0,-90));
		check(pack.schedule('cmod','main',1,0,0.5));
		check(pack.schedule('snapX','main',1,0,1));
		check(pack.schedule('snapXInterval','main',1,0,24));
		pack.update(500,1);
		var angled = {line:'player',lane:0,x:502.,y:150.,z:0.,distance:50.,sampleTime:700.,songTime:500.,
			receptor:false,sustain:false};
		pack.evaluate(stage,angled,point);
		close(point.x,504);
		close(point.y,100);
		close(point.z,-100);
		check(pack.schedule('centerRotateY','main',2,0,180));
		pack.update(1000,2);
		var rotated = {line:'player',lane:0,x:400.,y:106.,z:0.,distance:0.,receptor:true,sustain:false,localX:10.};
		pack.evaluate(stage,rotated,point);
		close(point.x,1280 - 384 + 5);
		close(point.y,106);
		close(point.z,0);

		var left = new modchart.pmr.math.MotionVector3(640,360,-12);
		var right = new modchart.pmr.math.MotionVector3(640,360,12);
		var next = new modchart.pmr.math.MotionVector3(641,360,0);
		modchart.pmr.geometry.HoldGeometry.align(left,right,next,camera,1);
		close(left.y,372);
		close(right.y,348);
		close(left.x,640);
		close(right.x,640);
		var tip = new modchart.pmr.math.MotionVector3();
		var visibility = new MotionSession();
		var fadeView = visibility.views.get('main');
		check(visibility.schedule('sudden','main',0,0,1));
		check(visibility.schedule('suddenGlow','main',1,0,0));
		check(visibility.schedule('glow','main',2,0,0));
		check(visibility.schedule('suddenGlow','main',2,0,1));
		for (beat in 0...3) {
			visibility.update(beat * 500,beat);
			var fading:modchart.pmr.modifiers.MotionModifier.MotionSample = {
				line:'player',lane:0,x:0.,y:400.,z:0.,distance:400.,receptor:false,sustain:false,center:true
			};
			visibility.evaluate(fadeView,fading,point);
			close(fading.opacity,0.5);
			close(fading.glow,0);
		}
		var route = new MotionSession();
		var routeView = route.views.get('main');
		var path:modchart.pmr.modifiers.PathEffect = cast route.effect(routeView,'path').modifier;
		check(path.setPath([new modchart.pmr.math.MotionVector3(),new modchart.pmr.math.MotionVector3(100,100,50)],2));
		check(route.schedule('path','main',0,0,1));
		check(route.schedule('pathBound','main',0,0,100));
		check(route.schedule('pathMode','main',0,0,3));
		check(route.schedule('pathDriveSpeed','main',0,0,1));
		route.update(150,0.3);
		var routed = {line:'player',lane:2,x:10.,y:20.,z:0.,distance:0.,receptor:true,sustain:false};
		route.evaluate(routeView,routed,point);
		close(point.x,60);
		close(point.y,70);
		close(point.z,25);
		close(routeView.pathAlpha('player',2),1);
		check(route.schedule('arrowPathAlpha','main',0,0,1));
		check(route.schedule('arrowPathAlpha','main',1,0,0));
		route.update(500,1);
		close(routeView.pathAlpha('player',2),0);
		route.update(150,0.3,true);
		close(routeView.pathAlpha('player',2),1);

		var paths = new MotionSession();
		var field = paths.views.get('main');
		paths.addLaneLayer(field,'path2','path',2);
		check(paths.schedule('path2','main',0,0,0));
		check(paths.schedule('path','main',1,0,1));
		check(paths.schedule('path2','main',2,0,0.75));
		check(paths.schedule('path','main',3,0,0));
		for (beat in 0...4) {
			paths.update(beat * 500,beat);
			close(field.pathAlpha('player',2),[0.,1.,0.75,0.][beat]);
			close(field.pathAlpha('player',1),[0.,1.,1.,0.][beat]);
		}
		paths.update(500,1,true);
		close(field.pathAlpha('player',2),1);
		check(field.graph.straightPath && field.graph.sharesHoldEdges);
		check(paths.schedule('scrollAngleX','main',1,0,30));
		check(paths.schedule('drunk','main',2,0,1));
		check(paths.schedule('drugged','main',3,0,1));
		paths.update(500,1);
		check(field.graph.straightPath && field.graph.sharesHoldEdges);
		paths.update(1000,2);
		check(!field.graph.straightPath && field.graph.sharesHoldEdges);
		paths.update(1500,3);
		check(!field.graph.sharesHoldEdges);
		paths.update(500,1,true);
		check(field.graph.straightPath && field.graph.sharesHoldEdges);
		check(!routeView.graph.straightPath);

		var opacity = new MotionSession();
		var opacityView = opacity.views.get('main');
		for (name in ['glow','alphaGlow','holdAlphaGlow','noteAlphaGlow','receptorAlphaGlow'])
			check(opacity.schedule(name,'main',0,0,1));
		for (name in ['noteAlpha','holdAlpha','receptorAlpha'])
			check(opacity.schedule(name,'main',0,0,0.5));
		check(opacity.change(opacityView,opacityView.layer('alpha'),null,0,0,0.5,false,false,null));
		opacity.update(0,0);
		for (kind in 0...3) {
			var sample = {line:'player',lane:0,x:0.,y:0.,z:0.,distance:0.,receptor:kind == 0,sustain:kind == 1,center:true};
			opacity.evaluate(opacityView,sample,point);
			close(sample.opacity,kind == 1 ? 0.125 : 0.25);
			close(sample.glow,0);
		}

		var curve = new MotionSession();
		var curveView = curve.views.get('main');
		curveView.resize(1280,720);
		check(curve.schedule('scrollAngleX','main',0,0,90));
		check(curve.schedule('curvedScrollZ','main',0,0,1));
		check(curve.schedule('xmod','main',0,0,2));
		check(curve.schedule('reverse','main',1,0,1));
		check(curve.schedule('scrollAngleY','main',2,0,90));
		check(curve.schedule('curvedScrollPeriod','main',3,0,1));
		for (sign in [1.,-1.]) for (beat in 0...4) {
			curve.update(beat * 500,beat);
			var d = sign * 162;
			var sample = {line:'player',lane:0,x:400.,y:100 + d,z:0.,distance:d,scrollSign:sign,
				reverseTravel:520 * sign,sampleTime:beat * 500 + 360.,songTime:beat * 500.,receptor:false,sustain:false};
			curve.evaluate(curveView,sample,point);
			close(point.x,400 + (beat == 0 ? -2 * d : beat == 1 ? 2 * d : 0));
			close(point.y,100 + (beat == 0 ? 0 : 520 * sign) + (beat == 2 ? 2 * d : 0));
			close(point.z,beat == 3 ? 2 * d : 0);
		}
		var directed = new MotionSession();
		var directedView = directed.views.get('main');
		check(directed.schedule('xmod','main',0,0,2));
		check(directed.schedule('reverse','main',1,0,1));
		check(directed.schedule('scrollAngleZ','main',2,0,90));
		for (sign in [1.,-1.]) for (beat in 0...3) {
			directed.update(beat * 500,beat);
			var sample = {line:'player',lane:0,x:400.,y:100 + 40 * sign,z:0.,distance:40 * sign,scrollSign:sign,
				scrollAngle:Math.PI / 2,reverseTravel:520 * sign,receptor:false,sustain:true};
			directed.evaluate(directedView,sample,point);
			close(point.x,400 + (beat == 0 ? -80 : beat == 1 ? 80 : 0) * sign);
			close(point.y,100 + (beat == 0 ? 0 : beat == 1 ? 520 : 600) * sign);
		}
		var intensity = new MotionSession();
		var intensityView = intensity.views.get('main');
		check(intensity.schedule('sawtooth','main',0,0,1));
		check(intensity.schedule('bumpyY','main',0,0,-1));
		check(intensity.schedule('bumpyYMult','main',0,0,2));
		check(intensity.schedule('flip','main',0,0,1));
		check(intensity.schedule('invert','main',0,0,1));
		intensity.update(0,0);
		var wobble = {line:'player',lane:0,x:100.,y:100.,z:0.,distance:50.4,arrowSize:112.,laneCount:4,
			songTime:0.,sampleTime:112.,receptor:false,sustain:false,flipOffset:336.,invertOffset:112.,flippedPairOffset:-112.};
		intensity.evaluate(intensityView,wobble,point);
		close(point.x,100 + 224 + 56);
		close(point.y,100 - 80 * Math.sin(1.12 / 0.45));

		var orbit = new MotionSession();
		var orbitView = orbit.views.get('main');
		orbitView.resize(1280,720);
		check(orbit.schedule('radionic','main',0,0,1));
		check(orbit.schedule('angleZ','main',0,0,60));
		check(orbit.schedule('confusionOffset','main',0,0,30));
		check(orbit.schedule('scrollAngleX','main',0,0,90));
		check(orbit.schedule('worldZ','main',0,0,150));
		check(orbit.schedule('worldViewZ','main',0,0,-50));
		orbit.update(0,0);
		var corners = [];
		for (dx in [-20.,20.]) for (dy in [-20.,20.]) {
			var vertex = {line:'player',lane:0,x:500. + dx,y:300. + dy,z:0.,distance:200.,localX:dx,localY:dy,
				receptorX:500.,receptorY:100.,receptor:false,sustain:false,depthFactor:-orbitView.camera.focalLength * 0.001};
			orbit.evaluate(orbitView,vertex,point);
			check(orbitView.camera.project(point,point));
			close(point.z,1 / 0.7);
			corners.push(point.x);
			corners.push(point.y);
		}
		close(corners[2] - corners[0],-64 / 0.7);
		close(corners[3] - corners[1],0);
		close(corners[4] - corners[0],0);
		close(corners[5] - corners[1],64 / 0.7);

		var stopped = new MotionSession();
		var stopView = stopped.views.get('main');
		check(stopped.schedule('scrollStopStart','main',0,0,200));
		check(stopped.schedule('scrollStopLength','main',0,0,100));
		check(stopped.schedule('mmod','main',0,0,0.25));
		stopped.update(100,0.2);
		var halted = {line:'player',lane:0,x:100.,y:235.,z:0.,distance:135.,songTime:100.,sampleTime:400.,receptor:false,sustain:false};
		stopped.evaluate(stopView,halted,point);
		close(point.y,150);

		var start = new modchart.pmr.math.MotionVector3(400,200,30);
		var capCamera = new modchart.pmr.rendering.Projection(640,360,1000);
		var capEnd = new modchart.pmr.math.MotionVector3(640,460,-500);
		start.set(640,360,0);
		var fraction = modchart.pmr.geometry.HoldGeometry.capFraction(start,capEnd,capCamera,32);
		capEnd.set(640,360 + 100 * fraction,-500 * fraction);
		check(capCamera.project(capEnd,point));
		close(point.y,392);
		close(modchart.pmr.geometry.HoldGeometry.capFraction(start,capEnd,capCamera,40),1);
		start.set(400,200,30);
		for (speed in [0.05,1.,5.]) {
			next.set(400 + speed * 3,200 + speed * 4,30);
			modchart.pmr.geometry.HoldGeometry.extend(start,next,tip,40);
			close(tip.x,424);
			close(tip.y,232);
			close(tip.z,30);
		}
	}
}
