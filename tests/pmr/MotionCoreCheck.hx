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
		check(scene.addLayer('echo','pulse','tipsy',1,'add',1,6,'receptor'));
		check(scene.schedule('pulse','echo',0,0,1));
		scene.update(0,0);
		scene.evaluate(echo,sample,point);
		close(point.x,10 - 40 * Math.sin(6 * 1.8));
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
		var main = chart.views.get('main');
		var effect = chart.effect(main,'reverse');
		check(chart.change(main,effect,'player',4,4,1,false,false,null));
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
	}
}
