package modchart.backend.graphics.renderers;

using flixel.util.FlxColorTransformUtil;

private final class HoldSegmentOutput {
	public final origin:Vector3 = new Vector3();
	public final left:Vector3 = new Vector3();
	public final right:Vector3 = new Vector3();
	public final worldLeft:Vector3 = new Vector3();
	public final worldRight:Vector3 = new Vector3();
	public var leftDistance:Float = 0;
	public var rightDistance:Float = 0;
	public final modifierPos:Vector3 = new Vector3();
	public var visuals:VisualParameters = {};
	public final modifierOutput:ModifierOutput;
	public var depth:Float = 0;
	public var clipped:Bool = false;

	public function new() {
		modifierOutput = {pos: modifierPos, visuals: visuals};
	}
}

final __matrix:Matrix = new Matrix();

#if !openfl_debug
@:fileXml('tags="haxe,release"')
@:noDebug
#end
final class HoldRenderer extends BaseRenderer<FlxSprite> {
	private var __lastHoldSubs:Int = -1;

	/** Debug: total getPath() calls in the last frame across all holds. */
	public var dbgGetPathCalls:Int = 0;
	public var collectDebugStats:Bool = false;

	var _indices:openfl.Vector<Int>;
	var _indicesBySubs:Array<openfl.Vector<Int>> = [];
	final _clipper:NearPlaneClipper = new NearPlaneClipper();
	final _segmentA:HoldSegmentOutput = new HoldSegmentOutput();
	final _segmentB:HoldSegmentOutput = new HoldSegmentOutput();
	final _rawSegmentA:HoldSegmentOutput = new HoldSegmentOutput();
	final _rawSegmentB:HoldSegmentOutput = new HoldSegmentOutput();
	final _directionPos:Vector3 = new Vector3();
	final _directionVisuals:VisualParameters = {};
	final _directionOutput:ModifierOutput;
	final _rotationScratch:Vector3 = new Vector3();
	final _fieldRotationScratch:Vector3 = new Vector3();
	final _viewScratch:Vector3 = new Vector3();
	final _tailScratch:Vector3 = new Vector3();
	final _basePos:Vector3 = new Vector3();
	final _parentPos:Vector3 = new Vector3();
	final _parentVisuals:VisualParameters = {};
	final _parentOutputBuffer:ModifierOutput;

	// UVT cache: avoids re-computing identical UV data every frame for the same hold tile
	var _uvtCacheKeys:Array<Dynamic> = [];
	var _uvtCacheSubsKeys:Array<Int> = [];
	var _uvtCacheVals:Array<openfl.Vector<Float>> = [];

	// Frame slots mirror ArrowRenderer: memory follows peak simultaneous holds,
	// never every Note object that existed during the song.
	var _slots:Array<HoldRenderSlot> = [];
	var _slotIndex:Int = 0;
	public var dbgSlotsReused(default, null):Int = 0;

	public inline function beginFrame():Void {
		_slotIndex = 0;
		__lastPlayer = -1;
		dbgGetPathCalls = 0;
		dbgSlotsReused = 0;
	}

	inline private function nextSlot(subs:Int):HoldRenderSlot {
		if (_slotIndex >= _slots.length)
			_slots.push(new HoldRenderSlot());
		else if (collectDebugStats)
			dbgSlotsReused++;
		final slot = _slots[_slotIndex++];
		slot.ensureCapacity(subs);
		return slot;
	}

	private function _getCachedUVT(item:FlxSprite, subs:Int):openfl.Vector<Float> {
		final frame = item.frame;
		for (i in 0..._uvtCacheKeys.length)
			if (_uvtCacheKeys[i] == frame && _uvtCacheSubsKeys[i] == subs)
				return _uvtCacheVals[i];
		final uvt:openfl.Vector<Float> = ModchartUtil.getHoldUVT(item, subs);
		_uvtCacheKeys.push(frame);
		_uvtCacheSubsKeys.push(subs);
		_uvtCacheVals.push(uvt);
		return uvt;
	}

	public function new(parent:PlayField) {
		super(parent);
		_directionOutput = {pos: _directionPos, visuals: _directionVisuals};
		_parentOutputBuffer = {pos: _parentPos, visuals: _parentVisuals};

		parent.setPercent('dizzyHolds', 1, -1);
	}

	inline private function __rotateTailInto(pos:Vector3):Vector3 {
		if (__parentOutput == null || (__rotateX == 0 && __rotateY == 0 && __rotateZ == 0))
			return pos;

		_tailScratch.setTo(pos.x - __parentOutput.rawX, pos.y - __parentOutput.rawY, pos.z - __parentOutput.rawZ);
		ModchartUtil.rotate3DVectorInto(_tailScratch, __rotateX, __rotateY, __rotateZ, _tailScratch);
		pos.setTo(__parentOutput.rawX + _tailScratch.x, __parentOutput.rawY + _tailScratch.y, __parentOutput.rawZ + _tailScratch.z);
		return pos;
	}

	/** Screen-space length between the centers of two hold cross-sections. */
	@:noCompletion
	inline private function getSegmentScreenLength(first:HoldSegmentOutput, second:HoldSegmentOutput):Float {
		final startX = (first.left.x + first.right.x) * 0.5;
		final startY = (first.left.y + first.right.y) * 0.5;
		final endX = (second.left.x + second.right.x) * 0.5;
		final endY = (second.left.y + second.right.y) * 0.5;
		final deltaX = endX - startX;
		final deltaY = endY - startY;
		return Math.sqrt(deltaX * deltaX + deltaY * deltaY);
	}

	/**
	 * Returns the normal points along the hold path at specific hitTime using.
	 *
	 * Based on schmovin' hold system
	 * @param basePos The hold position per default
	 * @see https://en.wikipedia.org/wiki/Unit_circle
	 */
	@:noCompletion
	inline private function getHoldSegmentInto(hold:FlxSprite, basePos:Vector3, params:ArrowData, dest:HoldSegmentOutput, doClip:Bool = true):HoldSegmentOutput {
		@:privateAccess
		var holdTime = params.hitTime;
		var parentTime = __cachedHoldParentTime;
		var clipped = false;

		var holdDistance = params.distance;
		var parentDistance = Math.max(0, parentTime - __cachedSongPos);

		params.hitTime = FlxMath.lerp(parentTime, holdTime, __long);
		params.sampleTime = FlxMath.lerp(parentTime, params.sampleTime != null ? params.sampleTime : holdTime, __long);
		params.distance = FlxMath.lerp(parentDistance, holdDistance, __long);

		// not this
		if (doClip && params.hitten && params.distance < 0) {
			final shift = -params.distance;
			params.hitTime += shift;
			params.sampleTime += shift;
			params.distance = 0;
			clipped = true;
		}

		if (collectDebugStats) dbgGetPathCalls++;
		var origin:ModifierOutput = parent.getNotePathInto(copyVec3(basePos, _pathInputA), params, dest.modifierOutput, dest.modifierPos, dest.visuals);
		dest.visuals = origin.visuals;
		final size = origin.visuals.holdWidth > 0 ? origin.visuals.holdWidth * .5 : __cachedHoldHalfWidth;
		final curPoint = dest.origin;
		final scriptX = __cachedHoldScriptX;
		final scriptY = __cachedHoldScriptY;
		if (scriptX != 0 || scriptY != 0) {
			_viewScratch.setTo(origin.rawX + scriptX, origin.rawY + scriptY, origin.rawZ);
			final shifted = this.view.transformVector(_viewScratch);
			curPoint.setTo(shifted.x, shifted.y, 0);
		} else curPoint.setTo(origin.pos.x, origin.pos.y, 0);
		final depth = (origin.pos.z - 1) * 1000;
		final worldX = origin.rawX + scriptX;
		final worldY = origin.rawY + scriptY;
		final worldZ = origin.rawZ;

		var unitX = 0.0;
		var unitY = 1.0;

		if (Config.OPTIMIZE_HOLDS) {
			unitX = 0;
			unitY = 1;
		} else if (origin.visuals.holdDirection == 1) {
			unitX = 0;
			unitY = 1;
		} else if (origin.visuals.holdDirection == 2) {
			unitX = 1;
			unitY = 0;
		} else if (origin.visuals.holdDirection == 3) {
			final angle = origin.visuals.holdAngle * FlxAngle.TO_RAD;
			unitX = Math.cos(angle);
			unitY = Math.sin(angle);
		} else {
			if (collectDebugStats) dbgGetPathCalls++;
			final next = parent.getNotePathInto(copyVec3(basePos, _pathInputB), params, _directionOutput, _directionPos, _directionVisuals, 1, false, true);
			unitX = next.pos.x - origin.pos.x;
			unitY = next.pos.y - origin.pos.y;
			final unitLength = Math.sqrt(unitX * unitX + unitY * unitY);
			if (unitLength > 0.000001) { unitX /= unitLength; unitY /= unitLength; }
			else { unitX = 0; unitY = 1; }
		}

		final quad0 = dest.left;
		final quad1 = dest.right;
		quad0.setTo(-unitY * size, unitX * size, 0);
		quad1.setTo(unitY * size, -unitX * size, 0);

		final visuals = origin.visuals;
		var rotation = quad0;
		if (__dizzy != 0 && visuals.angleY != 0)
			rotation = ModchartUtil.rotate3DVectorInto(quad0, 0, visuals.angleY * __dizzy, 0, _rotationScratch);

		if (visuals.skewX != 0 || visuals.skewY != 0) {
			__matrix.identity();
			__matrix.b = ModchartUtil.tan(visuals.skewY * FlxAngle.TO_RAD);
			__matrix.c = ModchartUtil.tan(visuals.skewX * FlxAngle.TO_RAD);
			@:privateAccess final skewedX = __matrix.__transformX(rotation.x, rotation.y);
			@:privateAccess rotation.y = __matrix.__transformY(rotation.x, rotation.y);
			rotation.x = skewedX;
		}
		rotation.x *= visuals.scaleX;
		rotation.y *= visuals.scaleY;
		if (visuals.fieldAngleX != 0 || visuals.fieldAngleY != 0 || visuals.fieldAngleZ != 0)
			rotation = ModchartUtil.rotate3DVectorInto(rotation, visuals.fieldAngleX, visuals.fieldAngleY,
				visuals.fieldAngleZ, _fieldRotationScratch);

		final edgeX = rotation.x;
		final edgeY = rotation.y;
		final edgeZ = rotation.z;
		final worldEdgeX = edgeX * visuals.planeXX + edgeY * visuals.planeYX;
		final worldEdgeY = edgeX * visuals.planeXY + edgeY * visuals.planeYY;
		final worldEdgeZ = edgeX * visuals.planeXZ + edgeY * visuals.planeYZ + (edgeZ * 0.001 * Config.Z_SCALE);
		for (i in 0...2) {
			final sign = i == 0 ? 1.0 : -1.0;
			var quad = i == 0 ? quad0 : quad1;
			_viewScratch.setTo(worldX + sign * worldEdgeX, worldY + sign * worldEdgeY, worldZ + sign * worldEdgeZ);
			__rotateTailInto(_viewScratch);

			final world = i == 0 ? dest.worldLeft : dest.worldRight;
			world.setTo(_viewScratch.x, _viewScratch.y, _viewScratch.z);
			var projection = this.view.transformVector(_viewScratch);
			if (i == 0) dest.leftDistance = this.view.clipDistance;
			else dest.rightDistance = this.view.clipDistance;
			quad.x = projection.x;
			quad.y = projection.y;
			quad.z = projection.z;
		}
		dest.depth = depth;
		dest.clipped = clipped;
		return dest;
	}

	private var __long:Float = 0.0;
	private var __rotateX:Float = 0;
	private var __rotateY:Float = 0;
	private var __rotateZ:Float = 0;
	private var __dizzy:Float = 0;
	private var __straightHolds:Float = 0;
	private var __parentOutput:ModifierOutput;
	private var __centered2:Float = 0;
	private var basePos:Vector3;

	@:noCompletion
	inline private function updateIndices(subdivisionCount:Int) {
		if (subdivisionCount < _indicesBySubs.length && _indicesBySubs[subdivisionCount] != null) {
			_indices = _indicesBySubs[subdivisionCount];
			return;
		}
		_indices = new openfl.Vector<Int>(subdivisionCount * 6, true);
		while (_indicesBySubs.length <= subdivisionCount)
			_indicesBySubs.push(null);
		_indicesBySubs[subdivisionCount] = _indices;

		for (subdivision in 0...subdivisionCount) {
			var vertexPosition = subdivision * 4;
			var indexCount = subdivision * 6;

			_indices[indexCount] = vertexPosition;
			_indices[indexCount + 1] = vertexPosition + 1;
			_indices[indexCount + 2] = vertexPosition + 3;
			_indices[indexCount + 3] = vertexPosition;
			_indices[indexCount + 4] = vertexPosition + 2;
			_indices[indexCount + 5] = vertexPosition + 3;
		}
	}
	var __lastLong:Float = 0;
	var __lastC2:Float = 0;
	var __lastDizzy:Float = 0;
	var __lastStraightHolds:Float = 0;

	var __lastRX:Float = 0;
	var __lastRY:Float = 0;
	var __lastRZ:Float = 0;

	// Player-local modifier values reused across consecutive holds.
	var __lastPlayer:Int = -1;

	/** Pre-allocated ArrowData buffer reused by getArrowParams() to avoid per-segment heap allocation. */
	final _holdArrowBuf:ArrowData = {
		hitTime: 0,
		distance: 0,
		sourceTime: 0,
		lane: 0,
		player: 0,
		hitten: false,
		isTapArrow: false,
		straightHolds: false,
		isHoldBody: true
	};
	/** Pre-allocated ArrowData buffer for parentData (rotate path) to avoid per-hold heap allocation. */
	final _parentDataBuf:ArrowData = {
		hitTime: 0,
		distance: 0,
		sourceTime: 0,
		lane: 0,
		player: 0,
		hitten: false,
		isTapArrow: false,
		straightHolds: false,
		isHoldBody: false
	};
	/** Reused path input vectors to avoid allocating basePos.clone() for every getPath call. */
	final _pathInputA:Vector3 = new Vector3();
	final _pathInputB:Vector3 = new Vector3();

	// Cached hold metadata used by getArrowParams() in the subdivision loop.
	var __cachedHoldPlayer:Int = 0;
	var __cachedHoldLane:Int = 0;
	var __cachedHoldHitTime:Float = 0;
	var __cachedHoldParentTime:Float = 0;
	var __cachedHoldHitten:Bool = false;
	var __cachedSongPos:Float = 0;
	var __cachedHoldHalfWidth:Float = 0;
	var __cachedHoldScriptX:Float = 0;
	var __cachedHoldScriptY:Float = 0;

	inline private function copyVec3(from:Vector3, into:Vector3):Vector3 {
		into.x = from.x;
		into.y = from.y;
		into.z = from.z;
		return into;
	}

	static function isHoldEnd(note:objects.Note):Bool
	{
		if (note.isSustainNote && note.modchartHoldLength > 0) return false;
		if (note.isSustainEnd) return true;
		if (note.isSustainNote && note.animation != null && note.animation.curAnim != null
			&& note.animation.curAnim.name.endsWith('holdend')) return true;
		return note.nextNote != null && !note.nextNote.isSustainNote;
	}

	static function holdLength(note:objects.Note):Float
	{
		if (note.modchartHoldLength > 0) return note.modchartHoldLength;
		final next = note.nextNote;
		if (next != null && note.parent != null && next.isSustainNote && next.parent == note.parent)
		{
			final interval = next.strumTime - note.strumTime;
			if (Math.isFinite(interval) && interval > 0) return interval;
		}
		if (Math.isFinite(note.sustainStepLength) && note.sustainStepLength > 0) return note.sustainStepLength;
		return note.parent != null ? Conductor.getCrotchetAtTime(note.parent.strumTime) / 4 : Manager.instance.holdStepLength;
	}

	override public function prepare(item:FlxSprite):Null<DrawCommand> {
		if (item == null || item.graphic == null || item.frame == null) {
			return null;
		}

		if (item.alpha <= 0) {
			return null;
		}

		Manager.HOLD_SIZE = item.width;
		Manager.HOLD_SIZEDIV2 = item.width * .5;

		final holdNote:objects.Note = cast item;
		final REQUESTED_SUBDIVISIONS = Std.int(Math.max(1, Manager.instance.holdSubdivisions));
		final player = ModchartUtil.notePlayer(holdNote);
		final lane = holdNote.noteData;
		final hitten = holdNote.wasGoodHit;
		final holdHitTime = holdNote.strumTime;
		final holdParentTime = holdNote.parent != null ? holdNote.parent.strumTime : holdHitTime;
		final songPosNow = parent.state.songPosition;

		__cachedHoldPlayer = player;
		__cachedHoldLane = lane;
		__cachedHoldHitTime = holdHitTime;
		__cachedHoldParentTime = holdParentTime;
		__cachedHoldHitten = hitten;
		__cachedSongPos = songPosNow;
		__cachedHoldHalfWidth = item.frame.frame.width * item.scale.x * .5;
		__cachedHoldScriptX = BaseRenderer.noteScriptOffsetX(holdNote);
		__cachedHoldScriptY = BaseRenderer.noteScriptOffsetY(holdNote);

		basePos = _basePos;
		basePos.setTo(Manager.instance.receptorPositionX(lane, player) + Manager.ARROW_SIZEDIV2,
			Manager.instance.receptorPositionY(lane, player) + Manager.ARROW_SIZEDIV2, 0);

		final holdIsEnd:Bool = isHoldEnd(holdNote);
		var lastData:ArrowData = null;
		var lastSegment:Null<HoldSegmentOutput> = null;

		var canDraw = false;

		final canUseLast = __lastPlayer == player;

		// refresh global mods percents
		__long = canUseLast ? __lastLong : (__lastLong = parent.getPercent('longHolds', player) - parent.getPercent('shortHolds', player) + 1);
		__centered2 = canUseLast ? __lastC2 : (__lastC2 = parent.getPercent('centered2', player));
		__dizzy = canUseLast ? __lastDizzy : (__lastDizzy = parent.getPercent('dizzyHolds', player));
		__straightHolds = canUseLast ? __lastStraightHolds : (__lastStraightHolds = parent.getPercent('straightHolds', player));

		__rotateX = canUseLast ? __lastRX : (__lastRX = parent.getPercent('holdRotateX', player));
		__rotateY = canUseLast ? __lastRY : (__lastRY = parent.getPercent('holdRotateY', player));
		__rotateZ = canUseLast ? __lastRZ : (__lastRZ = parent.getPercent('holdRotateZ', player));

		var parentTime = holdParentTime;
		_parentDataBuf.hitTime = parentTime;
		// this fixed the clipping gaps
		_parentDataBuf.distance = Math.max(0, parentTime - songPosNow);
		_parentDataBuf.sourceTime = parentTime;
		_parentDataBuf.strumTime = holdHitTime;
		_parentDataBuf.sampleTime = parentTime;
		_parentDataBuf.lane = lane;
		_parentDataBuf.player = player;
		_parentDataBuf.hitten = hitten;
		_parentDataBuf.isTapArrow = true;
		_parentDataBuf.straightHolds = __straightHolds > 0;
		_parentDataBuf.isHoldBody = false;
		final parentData = _parentDataBuf;
		if (__rotateX != 0 || __rotateY != 0 || __rotateZ != 0) {
			if (collectDebugStats) dbgGetPathCalls++;
			__parentOutput = parent.getNotePathInto(copyVec3(basePos, _pathInputA), parentData, _parentOutputBuffer, _parentPos, _parentVisuals);
		} else __parentOutput = null;

		// Match FunkinModchart's fixed subdivision flow. Reducing a hold to one
		// adaptive quad changes modifier curves and creates blocky alpha patterns.
		final HOLD_SUBDIVISIONS = REQUESTED_SUBDIVISIONS;
		// Preserve the authored cap aspect ratio. Many note skins are not square
		// (the default hold end is 54x22), so using item.width stretches the tail.
		final holdHeight:Float = item.frame.frame.height * Math.abs(item.scale.y) * Config.HOLD_END_SCALE;
		final holdTimeScale = holdIsEnd ? Config.HOLD_END_SCALE : 1.0;
		final fullHoldTime:Float = holdLength(holdNote) * holdTimeScale;

		if (HOLD_SUBDIVISIONS != __lastHoldSubs)
			updateIndices(HOLD_SUBDIVISIONS);
		final slot = nextSlot(HOLD_SUBDIVISIONS);
		var vertices = slot.vertices;
		var transfTotal = slot.colors;
		var tID = 0;
		var vertPointer = 0;
		final holdTimeInterval:Float = fullHoldTime / HOLD_SUBDIVISIONS;
		var timeScale:Float = 1;
		var firstIteration:Bool = true;

		var hasC = false;
		var hasCOff = false;
		var needsClip = false;
		var anyVisible = false;
		var visibleDepth = 1e9;
		var nextSegment = _segmentA;
		var spareSegment = _segmentB;

		for (subIndex in 0...HOLD_SUBDIVISIONS) {
			var holdTimeProgress = holdTimeInterval * subIndex * timeScale;

			var out1:HoldSegmentOutput;
			var out2:HoldSegmentOutput;

			out1 = firstIteration ? getHoldSegmentInto(item, basePos,
				lastData != null ? lastData : getArrowParams(item, holdTimeProgress), nextSegment) : lastSegment;
			out2 = getHoldSegmentInto(item, basePos,
				(lastData = getArrowParams(item, holdTimeProgress + holdTimeInterval * timeScale)), spareSegment);

			if (firstIteration) {
				item._z = out1.depth;

				if (holdIsEnd) {
					var segmentLength = getSegmentScreenLength(out1, out2);

					// Clipping collapses the rendered endpoint onto the receptor. Measure
					// the unclipped cap so pressing a hold cannot inflate its tail.
					if (out1.clipped || out2.clipped) {
						final rawStart = getHoldSegmentInto(item, basePos, getArrowParams(item, holdTimeProgress), _rawSegmentA, false);
						final rawEnd = getHoldSegmentInto(item, basePos,
							getArrowParams(item, holdTimeProgress + holdTimeInterval), _rawSegmentB, false);
						segmentLength = getSegmentScreenLength(rawStart, rawEnd);
					}

					if (segmentLength > 0.000001) {
						final targetSegmentLength = holdHeight / HOLD_SUBDIVISIONS;
						// Compress the cap to its authored size, but never enlarge it.
						timeScale = Math.min(targetSegmentLength / segmentLength, 1.0);
						if (timeScale < 1.0)
							out2 = getHoldSegmentInto(item, basePos,
								(lastData = getArrowParams(item, holdTimeInterval * timeScale)), spareSegment);
					}
				}
			}

			__lastPlayer = player;
			lastSegment = out2;
			final swapSegment = nextSegment;
			nextSegment = spareSegment;
			spareSegment = swapSegment;

			// A hold can cross into sudden/hidden's visible range inside this quad.
			// Checking only the first endpoint used to discard that whole piece.
			if (out1.visuals.alpha > 0 || out2.visuals.alpha > 0)
				canDraw = true;

			var vertPos = (vertPointer++) * 8;
			final breakSection = out1.visuals.holdSection != out2.visuals.holdSection;
			vertices[vertPos] = out1.left.x;
			vertices[vertPos + 1] = out1.left.y;
			vertices[vertPos + 2] = out1.right.x;
			vertices[vertPos + 3] = out1.right.y;
			vertices[vertPos + 4] = breakSection ? out1.left.x : out2.left.x;
			vertices[vertPos + 5] = breakSection ? out1.left.y : out2.left.y;
			vertices[vertPos + 6] = breakSection ? out1.right.x : out2.right.x;
			vertices[vertPos + 7] = breakSection ? out1.right.y : out2.right.y;

			final worldBase = subIndex * 12;
			writeWorld(slot.world, worldBase, out1.worldLeft);
			writeWorld(slot.world, worldBase + 3, out1.worldRight);
			writeWorld(slot.world, worldBase + 6, breakSection ? out1.worldLeft : out2.worldLeft);
			writeWorld(slot.world, worldBase + 9, breakSection ? out1.worldRight : out2.worldRight);
			final distanceBase = subIndex * 4;
			slot.distances[distanceBase] = out1.leftDistance;
			slot.distances[distanceBase + 1] = out1.rightDistance;
			slot.distances[distanceBase + 2] = breakSection ? out1.leftDistance : out2.leftDistance;
			slot.distances[distanceBase + 3] = breakSection ? out1.rightDistance : out2.rightDistance;
			if (out1.leftDistance < 0 || out1.rightDistance < 0 || out2.leftDistance < 0 || out2.rightDistance < 0)
				needsClip = true;
			if (out1.leftDistance >= 0 || out1.rightDistance >= 0 || out2.leftDistance >= 0 || out2.rightDistance >= 0)
				anyVisible = true;
			if (visibleDepth > 1e6) {
				if (out1.leftDistance >= 0) visibleDepth = out1.left.z;
				else if (out1.rightDistance >= 0) visibleDepth = out1.right.z;
				else if (out2.leftDistance >= 0) visibleDepth = out2.left.z;
				else if (out2.rightDistance >= 0) visibleDepth = out2.right.z;
			}

			final negGlow = 1 - out1.visuals.glow;
			final absGlow = out1.visuals.glow * 255;

			var ctr = transfTotal[tID++];
			if (ctr == null) {
				ctr = new ColorTransform();
				transfTotal[tID - 1] = ctr;
			}
			ctr.redMultiplier = negGlow;
			ctr.greenMultiplier = negGlow;
			ctr.blueMultiplier = negGlow;
			ctr.alphaMultiplier = out1.visuals.alpha * item.alpha;
			ctr.redOffset = Math.round(out1.visuals.glowR * absGlow);
			ctr.greenOffset = Math.round(out1.visuals.glowG * absGlow);
			ctr.blueOffset = Math.round(out1.visuals.glowB * absGlow);
			ctr.alphaOffset = 0;

			if (ctr.hasRGBMultipliers() || ctr.alphaMultiplier != 1)
				hasC = true;
			if (ctr.hasRGBAOffsets())
				hasCOff = true;

			firstIteration = false;
		}

		if (!canDraw || !anyVisible)
			return null;
		if (item._z > 1e8 && visibleDepth < 1e6)
			item._z = (visibleDepth - 1) * 1000;

		final uv = _getCachedUVT(item, HOLD_SUBDIVISIONS);
		if (needsClip) {
			slot.ensureClipped(HOLD_SUBDIVISIONS);
			var visible = false;
			for (subIndex in 0...HOLD_SUBDIVISIONS)
				if (_clipper.clipHoldQuad(this.view, slot.world, slot.distances, uv, vertices, subIndex,
					slot.clippedVertices, slot.clippedUVs)) visible = true;
			if (!visible) return null;
		}

		final dc = slot.command;
		dc.parent = item;
		dc.graphic = item.graphic;
		dc.antialiasing = item.antialiasing;
		dc.blend = item.blend;
		dc.cameras = ModchartUtil.resolveCameras(parent, item, slot.cameras);
		dc.shader = item.shader;
		dc.vertices = needsClip ? slot.clippedVertices : vertices;
		dc.uvs = needsClip ? slot.clippedUVs : uv;
		dc.indices = needsClip ? slot.clippedIndices : _indices;
		dc.color = null;
		dc.colors = transfTotal;
		dc.isColored = hasC;
		dc.hasColorOffsets = hasCOff;
		dc.zIndex = 0;

		__lastHoldSubs = HOLD_SUBDIVISIONS;

		return dc;
	}

	inline private function writeWorld(buffer:openfl.Vector<Float>, offset:Int, point:Vector3):Void {
		buffer[offset] = point.x;
		buffer[offset + 1] = point.y;
		buffer[offset + 2] = point.z;
	}

	inline private function getArrowParams(arrow:FlxSprite, posOff:Float = 0):ArrowData {
		final timeC2 = flixel.FlxG.height * 0.25 * __centered2;
		final hitTime = __cachedHoldHitTime;

		var pos = (hitTime - __cachedSongPos) + posOff;
		pos += timeC2;

		// Reuse _holdArrowBuf to avoid a heap allocation per segment.
		_holdArrowBuf.hitTime = hitTime + posOff + timeC2;
		_holdArrowBuf.distance = pos;
		_holdArrowBuf.sourceTime = __cachedHoldParentTime;
		_holdArrowBuf.strumTime = hitTime;
		_holdArrowBuf.sampleTime = hitTime + posOff;
		_holdArrowBuf.lane = __cachedHoldLane;
		_holdArrowBuf.player = __cachedHoldPlayer;
		_holdArrowBuf.hitten = __cachedHoldHitten;
		_holdArrowBuf.isTapArrow = true;
		_holdArrowBuf.straightHolds = __straightHolds > 0;
		_holdArrowBuf.isHoldBody = true;
		return _holdArrowBuf;
	}

	override function dispose() {
		_uvtCacheKeys = [];
		_uvtCacheSubsKeys = [];
		_uvtCacheVals = [];
		_indicesBySubs = [];
		_slots.resize(0);
	}
}

private class HoldRenderSlot {
	public var vertices:openfl.Vector<Float> = new openfl.Vector<Float>(0, true);
	public var colors:NativeVector<ColorTransform> = new NativeVector<ColorTransform>(0);
	public var world:openfl.Vector<Float>;
	public var distances:openfl.Vector<Float>;
	public var clippedVertices:openfl.Vector<Float>;
	public var clippedUVs:openfl.Vector<Float>;
	public var clippedIndices:openfl.Vector<Int>;
	public final cameras:Array<FlxCamera> = [];
	public final command:DrawCommand;
	var capacity:Int = 0;

	public function new() {
		command = {parent: null, graphic: null, antialiasing: false, blend: null, shader: null, cameras: cameras,
			vertices: vertices, uvs: null, indices: null, isColored: false, hasColorOffsets: false, color: null, colors: colors, zIndex: 0};
	}

	public function ensureClipped(subs:Int):Void {
		if (clippedVertices != null && clippedVertices.length == subs * 16) return;
		clippedVertices = new openfl.Vector<Float>(subs * 16, true);
		clippedUVs = new openfl.Vector<Float>(subs * 24, true);
		clippedIndices = NearPlaneClipper.indices(subs);
	}

	public function ensureCapacity(subs:Int):Void {
		if (subs == capacity)
			return;
		capacity = subs;
		vertices = new openfl.Vector<Float>(capacity * 8, true);
		world = new openfl.Vector<Float>(capacity * 12, true);
		distances = new openfl.Vector<Float>(capacity * 4, true);
		colors = new NativeVector<ColorTransform>(capacity);
		for (i in 0...colors.length) colors[i] = new ColorTransform();
	}
}
