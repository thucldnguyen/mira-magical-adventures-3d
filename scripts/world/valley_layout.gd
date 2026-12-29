extends RefCounted

const HALF := Vector2(64,56)
# Ground trails use X,Z in metres. Each ends inside a sheltered clearing.
const START := Vector2(0,1.8)
const TRAILS := {
	"white":[START,Vector2(-24,1.8),Vector2(-24,-21),Vector2(-50,-21),Vector2(-50,-35)],
	"golden":[START,Vector2(34,1.8),Vector2(34,17),Vector2(51,17),Vector2(51,-11)],
	"gray":[START,Vector2(-8,1.8),Vector2(-8,32),Vector2(-34,32),Vector2(-34,46)]
}
# Endpoints of the ridges. Leave wide openings around both ends.
const RIDGES := [
	[Vector2(-19,-11),Vector2(-6,-11)],
	[Vector2(-34,-15),Vector2(-34,7)],
	[Vector2(-44,-28),Vector2(-21,-28)],
	[Vector2(-56,-42),Vector2(-39,-42)],
	[Vector2(41,-24),Vector2(41,11)],
	[Vector2(48,-18),Vector2(59,-18)],
	[Vector2(24,23),Vector2(48,23)],
	[Vector2(-42,14),Vector2(-14,14)],
	[Vector2(-27,18),Vector2(-27,26)],
	[Vector2(-28,39),Vector2(2,39)],
	[Vector2(-42,34),Vector2(-42,48)]
]

static func ground(p: Vector2) -> Vector3:
	return Vector3(p.x,0,p.y)

static func den(id: String) -> Vector3:
	return ground(TRAILS[id].back())

# Shared mask for dirt, verge planting and path stones. One pixel per 25 cm.
static func paths() -> Image:
	var image := Image.create(512,448,false,Image.FORMAT_R8)
	var lines := TRAILS.values()
	lines.append([Vector2(0,-5),START])
	for trail in lines:
		for i in range(1,trail.size()):
			var a: Vector2 = (trail[i-1]+HALF)*4
			var b: Vector2 = (trail[i]+HALF)*4
			for x in range(int(minf(a.x,b.x))-12,int(maxf(a.x,b.x))+13):
				for y in range(int(minf(a.y,b.y))-12,int(maxf(a.y,b.y))+13):
					var p := Vector2(x+0.5,y+0.5)
					var d := p.distance_to(Geometry2D.get_closest_point_to_segment(p,a,b))
					var weight := maxf(image.get_pixel(x,y).r,1.0-d/12)
					image.set_pixel(x,y,Color(weight,0,0))
	return image
