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
		check(scroll.schedule('legacyRotateY','main',0,0,180));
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
				receptor:false,sustain:false,laneCenterX:400.,laneCenterY:366.};
			curve.evaluate(lanes,arrow,point);
			close(point.x,256 - 2.25 * Math.pow(distance / 96,2));
		}
		curve.update(500,1);
		var target = {line:'player',lane:0,x:256.,y:106.,z:0.,distance:0.,receptor:true,sustain:false,
			laneCenterX:400.,laneCenterY:366.};
		curve.evaluate(lanes,target,point);
		close(point.y,360);
		close(point.z,-254);
		check(curve.schedule('fieldPitch','main',2,0,0));
		check(curve.schedule('legacyRotateX','main',2,0,90));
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
			close(point.x,400 + 1.5 * Math.pow(distance / 96,3));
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
	}
}
