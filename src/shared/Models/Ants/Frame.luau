--!strict
-- What a move may ask of a body in one frame. Pose clears one shared table, lets the moves add to it, then turns it
-- into joints. Angles in radians, lengths in studs. Pitch > 0 lifts the nose; a tail pitched > 0 tucks under the belly.
export type Frame = {
	-- the whole creature, feet included
	hop: number,
	leap: number, -- forwards
	-- body over planted feet
	pitch: number,
	yaw: number,
	roll: number,
	x: number,
	y: number,
	z: number, -- backwards
	headPitch: number,
	headYaw: number,
	headRoll: number,
	jaw: number, -- wider open
	tail: number, -- 1 = the abdomen's own striking pose, whichever way that species swings it
	tailPitch: number,
	tailYaw: number,
	armRight: number, -- claws and scythes: 1 = struck, below 0 = drawn back
	armLeft: number,
	armYaw: number, -- spread apart
	middle: number, -- the same for a single middle arm: stinger tail, horn, snout
	tip: number, -- and for its far end
	wing: number, -- both wings raised
	beat: number, -- change of the wingbeat's width, -1 = still
	feeler: number, -- antennae lifted
	spread: number, -- and turned outwards
	mallet: number, -- drumsticks: < 0 raised, > 0 on the skin
	drum: number, -- 1 = the sticks follow `mallet` instead of their own rhythm
	load: number, -- carried goods lifted
	coil: number, -- how far a long body rears its front end
	whirl: number, -- radians a weight on a thread swings out while it circles
	cast: number, -- and radians it flies forwards
	orb: number, -- how far a rolling ball is pushed ahead
	orbUp: number, -- and lifted
	-- feet
	pawRight: number, -- front foot off the ground, 0..1, towards the point below
	pawLeft: number,
	pawX: number, -- in leg lengths from the hip: outwards, up, back
	pawY: number,
	pawZ: number,
	kickRight: number, -- hind foot stretched out behind
	kickLeft: number,
	step: number, -- all but the hind feet, forwards
	stepUp: number,
	air: number, -- 1 = legs hang free
	splay: number, -- 1 = feet slid outwards
	limp: number, -- 1 = legs folded over the belly
}

local Frame = {}
function Frame.clear(f: Frame)
	f.hop, f.leap = 0, 0
	f.pitch, f.yaw, f.roll = 0, 0, 0
	f.x, f.y, f.z = 0, 0, 0
	f.headPitch, f.headYaw, f.headRoll = 0, 0, 0
	f.jaw, f.tail, f.tailPitch, f.tailYaw = 0, 0, 0, 0
	f.armRight, f.armLeft, f.armYaw = 0, 0, 0
	f.middle, f.tip = 0, 0
	f.wing, f.beat, f.feeler, f.spread = 0, 0, 0, 0
	f.mallet, f.drum, f.load, f.coil = 0, 0, 0, 0
	f.whirl, f.cast, f.orb, f.orbUp = 0, 0, 0, 0
	f.pawRight, f.pawLeft = 0, 0
	f.pawX, f.pawY, f.pawZ = 0, 0, 0
	f.kickRight, f.kickLeft = 0, 0
	f.step, f.stepUp = 0, 0
	f.air, f.splay, f.limp = 0, 0, 0
end
function Frame.new(): Frame
	local frame = {} :: any
	Frame.clear(frame)
	return frame
end
-- Asks for the front feet; where two moves want them at once they meet in between.
function Frame.paws(f: Frame, right: number, left: number, x: number, y: number, z: number)
	local held, more = math.max(f.pawRight, f.pawLeft), math.max(right, left)
	if more <= 0 then
		return
	end
	local k = more / (held + more)
	f.pawX += (x - f.pawX) * k
	f.pawY += (y - f.pawY) * k
	f.pawZ += (z - f.pawZ) * k
	f.pawRight += right
	f.pawLeft += left
end
return Frame
