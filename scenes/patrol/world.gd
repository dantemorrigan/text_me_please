extends "res://scenes/patrol/detail.gd"

const IRON = "262f32"
const GREEN = "35504c"
const BRASS = "a58958"
const PAPER = "ded4b6"
const WALL = "b9b29d"
const TRIM = "555950"
const GLOW = "ffb149"
const ICE = "afe8ff"
const DARK = "10171c"

var materials := {}
static var noise := NoiseTexture2D.new()
var doors := []
var targets := {}
var flicker: OmniLight3D
var tube: MeshInstance3D
var office_tube: MeshInstance3D
var bulb: MeshInstance3D
var office_light: OmniLight3D
var desk_light: OmniLight3D
var monitor: MeshInstance3D
var security: Camera3D
var car: Node3D
var steam: GPUParticles3D
var stream: MeshInstance3D
var mug: Node3D
var coffee: MeshInstance3D
var sandwich: Node3D
var radio: Node3D
var ash: Node3D
var clock_hand: Node3D
var rng := RandomNumberGenerator.new()

func group(parent, at=Vector3.ZERO):
	var n=Node3D.new()
	parent.add_child(n)
	n.position=at
	return n

func mat(color, finish=0):
	var key=str(color,"/",finish)
	if materials.has(key): return materials[key]
	var m
	if finish>0:
		m=ShaderMaterial.new()
		m.shader=preload("res://scenes/patrol/finish.gdshader")
		m.set_shader_parameter("paint",Color(color))
		m.set_shader_parameter("dirt",noise)
		m.set_shader_parameter("atlas",preload("res://scenes/patrol/wear.jpg"))
		m.set_shader_parameter("surface",finish)
	else:
		m=StandardMaterial3D.new()
		m.albedo_color=Color(color)
		if finish<0:
			m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	materials[key]=m
	return m

func mesh(parent, shape, at, color, finish=0):
	var n=MeshInstance3D.new()
	n.mesh=shape
	n.material_override=mat(color,finish)
	parent.add_child(n)
	n.position=at
	return n

func box(parent,at,size,color,finish=0):
	var shortest=minf(size.x,minf(size.y,size.z))
	var shape
	if finish==0 and shortest>.019 and size.length()<2.55:
		var r=minf(shortest*.26,.036)
		if color in ["623d32","57362b"]: r=shortest*.48
		shape=profile(size,r)
		finish=5
	else:
		shape=BoxMesh.new()
		shape.size=size
	return mesh(parent,shape,at,color,finish)

func cylinder(parent,at,r,h,color,top=-1.,finish=0):
	var shape=CylinderMesh.new()
	shape.height=h
	shape.bottom_radius=r
	shape.top_radius=r if top<0 else top
	shape.radial_segments=12
	shape.rings=1
	return mesh(parent,shape,at,color,5 if finish==0 else finish)

func oval(parent,at,size,color):
	var shape=SphereMesh.new()
	shape.radial_segments=12
	shape.rings=6
	var n=mesh(parent,shape,at,color,5)
	n.scale=size
	return n

func collider(body,at,size):
	var c=CollisionShape3D.new()
	c.shape=BoxShape3D.new()
	c.shape.size=size
	body.add_child(c)
	c.position=at

func barrier(parent,at,size):
	var body=StaticBody3D.new()
	parent.add_child(body)
	collider(body,at,size)
	return body

func solid(parent,at,size,color,finish=0):
	barrier(parent,at,size)
	return box(parent,at,size,color,finish)

func sign3(parent,at,words,height,color=PAPER,yaw=0.):
	var n=Label3D.new()
	parent.add_child(n)
	n.position=at
	n.rotation.y=yaw
	n.text=words
	n.font_size=64
	n.pixel_size=height/64.
	n.outline_size=0
	n.modulate=Color(color)
	return n

func lamp(parent,at,color,energy,radius,shadow=false):
	var l=OmniLight3D.new()
	parent.add_child(l)
	l.position=at
	l.light_color=Color(color)
	l.light_energy=energy
	l.omni_range=radius
	l.shadow_enabled=shadow
	l.distance_fade_enabled=true
	l.distance_fade_begin=13.
	l.distance_fade_shadow=6.
	l.distance_fade_length=3.
	l.omni_attenuation=1.35
	return l

func interact(parent,at,size,id):
	var a=Area3D.new()
	parent.add_child(a)
	a.position=at
	a.collision_layer=2
	a.collision_mask=0
	a.monitoring=false
	collider(a,Vector3.ZERO,size)
	targets[a]=id
	return a

func wall(x,z,w,yaw=0.):
	var root=group(self,Vector3(x,0,z))
	root.rotation.y=yaw
	barrier(root,Vector3(0,1.5,0),Vector3(w,3,.16))
	box(root,Vector3(0,.61,0),Vector3(w,1.22,.16),"647971",2)
	box(root,Vector3(0,2.11,0),Vector3(w,1.78,.16),WALL,2)
	for y in [.065,1.22,2.94]:
		box(root,Vector3(0,y,0),Vector3(w,.022 if y==1.22 else .13,.196),TRIM)
	return root

func frame(root):
	for s in [-1,1]:
		box(root,Vector3(s*.675,1.16,0),Vector3(.09,2.32,.24),IRON)
	box(root,Vector3(0,2.31,0),Vector3(1.44,.09,.24),IRON)
	solid(root,Vector3(0,2.68,0),Vector3(1.3,.65,.16),WALL,2)

func door(at,yaw,id):
	var root=group(self,at)
	root.rotation.y=yaw
	frame(root)
	var leaf=AnimatableBody3D.new()
	root.add_child(leaf)
	leaf.sync_to_physics=false
	leaf.position.x=-.62
	collider(leaf,Vector3(.62,1.13,0),Vector3(1.24,2.26,.072))
	box(leaf,Vector3(.62,1.13,0),Vector3(1.24,2.26,.072),GREEN,2)
	for s in [-1,1]:
		box(leaf,Vector3(.62,1.52,s*.045),Vector3(.48,.16,.02),IRON)
		sign3(leaf,Vector3(.62,1.52,s*.058),"  02  /  ДП  " if id=="office" else "ВЫХОД",.078,PAPER,0 if s==1 else PI)
		box(leaf,Vector3(1.11,1.04,s*.05),Vector3(.08,.27,.03),BRASS)
		box(leaf,Vector3(1.11,1.09,s*.089),Vector3(.045,.045,.093),TRIM)
		box(leaf,Vector3(1.04,1.09,s*.14),Vector3(.2,.035,.038),BRASS)
		box(leaf,Vector3(.62,.16,s*.04),Vector3(1.18,.24,.012),TRIM)
		for y in [.38,1.83]:
			for j in range(3):
				box(leaf,Vector3(.115+j*.036,y,s*.047),Vector3(.017,.116,.016),IRON)
		cylinder(leaf,Vector3(.62,1.68,s*.05),.022,.042,BRASS).rotation.x=PI/2
		for y in [.28,1.94]:
			cylinder(leaf,Vector3(0,y,s*.05),.026,.155,BRASS)
	targets[leaf]=id
	doors.append({"leaf":leaf,"id":id,"root":root,"angle":0.,"goal":0.})

func build():
	rng.seed=2102
	if not noise.noise:
		var f=FastNoiseLite.new()
		f.frequency=.046
		f.fractal_octaves=5
		noise.width=256
		noise.height=256
		noise.seamless=true
		noise.noise=f
	var sky=WorldEnvironment.new()
	var env=Environment.new()
	sky.environment=env
	add_child(sky)
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("202e44")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("879fc4")
	env.ambient_light_energy=.39
	env.fog_enabled=true
	env.fog_light_color=Color("344967")
	env.fog_density=.021
	solid(self,Vector3(-7,-.12,-6),Vector3(54,.24,32),"c5d5e0",4)
	for rect in [Vector3(0,8,6),Vector3(-4,18,2.8)]:
		var z=3 if rect.x==0 else -1.4
		box(self,Vector3(rect.x,-.012,z),Vector3(rect.y,.03,rect.z),"857e71",1)
		solid(self,Vector3(rect.x,3.1,z),Vector3(rect.y,.2,rect.z),WALL,2)
	wall(0,6,8)
	for s in [-1,1]: wall(s*4,3,6,PI/2)
	wall(-5.375,0,15.25)
	wall(4.275,0,1.45)
	wall(5,-1.4,2.8,PI/2)
	door(Vector3(2.9,0,0),0.,"office")
	door(Vector3(-13,0,-1.4),PI/2,"exit")
	for z in [-.375,-2.425]: wall(-13,z,.75,PI/2)
	office()
	hall()
	courtyard()

func desk(x,z,w):
	var d=group(self,Vector3(x,0,z))
	shadow(d,Vector3(0,.006+x*.0003,0),w*1.55,2.1)
	for side in [-1,1]: shadow(d,Vector3(side*(w/2-.28),.008,0),1.31,1.56,.86)
	barrier(d,Vector3(0,.44,0),Vector3(w,.88,.91))
	box(d,Vector3(0,.85,0),Vector3(w,.08,.94),"b48257",3)
	for s in [-1,1]:
		box(d,Vector3(s*(w/2-.28),.41,0),Vector3(.51,.82,.82),IRON)
		panel(d,Vector3(s*(w/2-.28),.41,.414),.503,.797,1)
		for j in 3:
			cable(d,[Vector3(s*(w/2-.28)-.064,.115+j*.249,.417),Vector3(s*(w/2-.28),.115+j*.249,.446),Vector3(s*(w/2-.28)+.064,.115+j*.249,.417)],.008)
	return d

func office():
	var d=desk(-1,.72,3.6)
	var pc=group(d,Vector3(0,.89,0))
	shadow(d,Vector3(0,.893,-.04),1.12,.91)
	shadow(d,Vector3(.79,.895,-.14),.56,.55)
	shadow(d,Vector3(1.34,.896,.12),.76,.46)
	shadow(d,Vector3(0,.894,.35),1.12,.362)
	shadow(d,Vector3(-1.3,.897,.13),.71,.76)
	cylinder(pc,Vector3(0,.05,0),.21,.1,TRIM)
	box(pc,Vector3(0,.36,-.09),Vector3(.68,.56,.45),"b1a78c")
	box(pc,Vector3(0,.37,.14),Vector3(.59,.456,.03),IRON)
	monitor=panel(pc,Vector3(0,.37,.164),.55,.41,0)
	for k in 6:
		box(pc,Vector3(.074+k*.024,.119,.14),Vector3(.016,.017,.024),TRIM)
	for k in 18:
		box(pc,Vector3(-.25+k*.029,.645,-.118),Vector3(.01,.004,.157),TRIM)
	sign3(pc,Vector3(-.19,.114,.145),"VECTRA   15",.022,DARK)
	box(pc,Vector3(.265,.118,.145),Vector3(.024,.009,.01),"78ffb4",-1)
	interact(pc,Vector3(0,.35,.08),Vector3(.71,.64,.33),"monitor")
	box(d,Vector3(0,.91,.35),Vector3(.69,.04,.207),TRIM)
	for row in 5:
		for col in 16:
			box(d,Vector3(-.303+col*.04,.935,.28+row*.036),Vector3(.035,.014,.031),PAPER if col%5 else WALL)
	oval(d,Vector3(.46,.93,.36),Vector3(.09,.07,.14),PAPER)
	for i in 7:
		box(d,Vector3(-1.32,.898+i*.009,.13),Vector3(.32,.008,.42),PAPER if i%2 else WALL).rotation.y=rng.randf_range(-.23,.23)
	for i in 4:
		box(d,Vector3(-1.68+.086*i,1.08,-.24),Vector3(.08,.38,.28),[GREEN,TRIM,"793a31",DARK][i])
		box(d,Vector3(-1.68+.086*i,1.11,-.095),Vector3(.055,.16,.01),PAPER)
	cylinder(d,Vector3(.8,.92,-.13),.154,.06,IRON)
	cylinder(d,Vector3(.8,1.23,-.13),.016,.63,BRASS)
	cylinder(d,Vector3(.8,1.52,-.13),.212,.18,GREEN,.09)
	bulb=cylinder(d,Vector3(.8,1.426,-.13),.2,.01,"ffe6a3",.2,-1)
	desk_light=lamp(d,Vector3(.8,1.36,-.13),"ffbc68",.76,2.45,true)
	interact(d,Vector3(.8,1.24,-.13),Vector3(.43,.69,.43),"lamp")
	radio=preload("res://assets/models/radio/dispatch_radio.glb").instantiate()
	d.add_child(radio)
	radio.position=Vector3(1.32,1.04,.12)
	var bounds=AABB()
	for part in radio.find_children("*","MeshInstance3D",true,false):
		bounds=bounds.merge(radio.global_transform.affine_inverse()*part.global_transform*part.get_aabb())
	radio.scale=Vector3.ONE*.43/maxf(.01,bounds.size.x)
	radio.position.y=.89-bounds.position.y*radio.scale.y
	interact(d,Vector3(1.32,1.07,.12),Vector3(.51,.4,.45),"radio")
	cable(d,[Vector3(.47,.939,.349),Vector3(.566,.909,.202),Vector3(.467,.904,-.247),Vector3(.217,.947,-.35)],.005)
	cable(d,[Vector3(-.23,.909,.28),Vector3(-.46,.901,.123),Vector3(-.426,.901,-.199),Vector3(-.22,.96,-.27)],.006)
	for k in 3:
		cable(d,[Vector3(-.11+k*.05,1.21,-.19),Vector3(-.42-k*.06,1.01,-.39),Vector3(-.54-k*.05,.685,-.53),Vector3(-.91+k*.17,.08,-.42),Vector3(-1.48,.04,-.24)],.013)
	var report=panel(d,Vector3(-1.321,.964,.128),.31,.41,2)
	report.rotation=Vector3(-PI/2,.12,0)
	var pen=cylinder(d,Vector3(-1.213,.98,.15),.009,.211,"343345")
	pen.rotation=Vector3(PI/2,.41,0)
	var cup=group(d,Vector3(-.684,.894,.025))
	cylinder(cup,Vector3(0,.084,0),.064,.168,TRIM,.077)
	cylinder(cup,Vector3(0,.17,0),.07,.004,DARK)
	for j in 8:
		var pencil=group(cup,Vector3(rng.randf_range(-.027,.027),.028,rng.randf_range(-.02,.02)))
		pencil.rotation.z=rng.randf_range(-.27,.27)
		pencil.rotation.x=rng.randf_range(-.27,.27)
		cylinder(pencil,Vector3(0,.142,0),.006,.28,[BRASS,IRON,"77311e"][j%3])
		cylinder(pencil,Vector3(0,.294,0),.006,.024,PAPER,.001)
	panel(self,Vector3(-3.31,1.81,.088),.68,.74,6)
	cable(self,[Vector3(-3.31,2.12,.131),Vector3(-3.34,2.56,.113),Vector3(-2.99,2.756,.136),Vector3(-.16,2.83,.133),Vector3(2.42,2.76,.128),Vector3(3.84,2.92,.17)],.021)
	var seat=group(self,Vector3(-1.85,0,1.96))
	seat.rotation.y=-.54
	shadow(seat,Vector3(0,.006,0),1.25,1.19)
	for s in [-1,1]:
		cylinder(seat,Vector3(s*.236,.628,.178),.019,.42,IRON)
		box(seat,Vector3(s*.3,.69,-.04),Vector3(.065,.055,.411),DARK)
		cylinder(seat,Vector3(s*.296,.61,-.183),.022,.19,IRON)
	barrier(seat,Vector3(0,.48,0),Vector3(.57,.96,.59))
	cylinder(seat,Vector3(0,.25,0),.052,.5,IRON)
	for i in 5:
		var leg=group(seat)
		leg.rotation.y=i*TAU/5
		box(leg,Vector3(0,.087,.122),Vector3(.046,.05,.31),IRON)
		oval(leg,Vector3(0,.044,.26),Vector3(.081,.088,.09),DARK)
	var pad=oval(seat,Vector3(0,.51,0),Vector3(.62,.166,.555),"623d32")
	pad.material_override=fabric(4)
	var back=oval(seat,Vector3(0,.881,.25),Vector3(.535,.447,.134),"57362b")
	back.rotation.x=.12
	back.material_override=fabric(4)
	box(self,Vector3(-1.55,2.02,.12),Vector3(1.84,.85,.07),"714e37",3)
	panel(self,Vector3(-1.88,2.02,.16),1.14,.832,8)
	notice(self,Vector3(-1.103,1.998,.171),0)
	notice(self,Vector3(-.839,2.045,.18),1)
	cylinder(self,Vector3(.19,2.24,.136),.27,.09,IRON).rotation.x=PI/2
	cylinder(self,Vector3(.19,2.24,.19),.24,.035,PAPER).rotation.x=PI/2
	for i in 12:
		var tick=group(self,Vector3(.19,2.24,.215))
		tick.rotation.z=i*PI/6
		box(tick,Vector3(0,.21,0),Vector3(.014,.04,.01),IRON)
	clock_hand=group(self,Vector3(.19,2.24,.23))
	box(clock_hand,Vector3(0,.085,0),Vector3(.01,.21,.01),"9b3429")
	box(self,Vector3(.127,2.29,.22),Vector3(.16,.02,.01),IRON).rotation.z=-.66
	pantry()
	for i in 4: locker(Vector3(-2.9+i*.62,0,5.55),PI,i)
	var board=group(self,Vector3(2,0,5.88))
	board.rotation.y=PI
	box(board,Vector3(0,1.72,0),Vector3(2.36,1.24,.05),GREEN)
	sign3(board,Vector3(0,2.14,.033),"ГРАФИК  ДЕЖУРСТВ     /     ДЕКАБРЬ",.093)
	panel(board,Vector3(-.658,1.66,.044),.93,.865,8)
	for i in 3: notice(board,Vector3(.084+i*.35,1.719,.041),i)
	panel(board,Vector3(.474,1.38,.05),.346,.119,2)
	for s in [-1,1]:
		for i in 4:
			var shelf=group(self,Vector3(s*3.64,0,2.5+i*.74))
			shelf.rotation.y=-s*PI/2
			solid(shelf,Vector3(0,.64,0),Vector3(.73,1.28,.55),TRIM)
			panel(shelf,Vector3(0,.642,.279),.725,1.265,1)
			shadow(shelf,Vector3(0,.007+i*.0006,.21),1.3,1.1)
			if i%2==0:
				for k in 6:
					var file=group(shelf,Vector3(-.25+.082*k,1.47,0))
					file.rotation.z=.09
					box(file,Vector3.ZERO,Vector3(.078,.38,.28),[TRIM,IRON,"683b30"][k%3])
					panel(file,Vector3(0,.038,.142),.049,.135,2)
					cylinder(file,Vector3(0,-.091,.143),.014,.01,DARK).rotation.x=PI/2
	office_light=ceiling(0,3.45,"ffdda8",1.58)
	office_tube=tube
	lamp(self,Vector3(-1,1.32,1.05),"75d4ff",.52,1.45)

func notice(parent,at,i):
	var n=group(parent,at)
	n.rotation.z=rng.randf_range(-.12,.12)
	panel(n,Vector3.ZERO,.286,.397,2)
	box(n,Vector3(0,.17,.008),Vector3(.025,.025,.01),"a03124")

func locker(at,yaw,i):
	var l=group(self,at)
	l.rotation.y=yaw
	solid(l,Vector3(0,1,0),Vector3(.61,2,.64),IRON)
	box(l,Vector3(0,1,.32),Vector3(.562,1.93,.036),GREEN,2)
	for j in 5: box(l,Vector3(0,1.81-j*.047,.344),Vector3(.32,.02,.018),DARK)
	sign3(l,Vector3(0,1.41,.349),"0"+str(i+1),.1)
	box(l,Vector3(.22,1,.37),Vector3(.031,.18,.06),BRASS)

func pantry():
	var d=desk(1.47,.72,1.26)
	box(d,Vector3(0,1.91,-.36),Vector3(1.3,.05,.35),"926b48",3)
	for i in 5:
		cylinder(d,Vector3(-.48+i*.16,2.04,-.35),.059,.205,TRIM if i%2 else BRASS)
	shadow(d,Vector3(-.26,.893,0),.84,.98)
	shadow(d,Vector3(.245,.895,.235),.58,.57)
	var brewer=group(d,Vector3(-.268,.89,-.06))
	box(brewer,Vector3(0,.29,-.107),Vector3(.43,.58,.22),DARK)
	box(brewer,Vector3(0,.508,.024),Vector3(.47,.192,.45),IRON)
	box(brewer,Vector3(0,.022,.04),Vector3(.45,.044,.45),IRON)
	for j in 10: box(brewer,Vector3(-.18+j*.04,.046,.128),Vector3(.018,.006,.213),TRIM)
	cylinder(brewer,Vector3(0,.38,.145),.032,.085,BRASS)
	sign3(brewer,Vector3(-.052,.51,.254),"КОФЕ  /  04",.045)
	box(brewer,Vector3(.163,.508,.252),Vector3(.066,.06,.021),"99ff98",-1)
	interact(brewer,Vector3(0,.31,.06),Vector3(.49,.65,.46),"brew")
	mug=group(brewer,Vector3(0,.05,.144))
	var shell=cylinder(mug,Vector3(0,.075,0),.058,.15,PAPER,.077)
	shell.mesh.cap_top=false
	shell.material_override=mat(PAPER).duplicate()
	shell.material_override.cull_mode=BaseMaterial3D.CULL_DISABLED
	var band=cylinder(mug,Vector3(0,.131,0),.076,.012,GREEN,.077)
	band.mesh.cap_top=false
	band.mesh.cap_bottom=false
	coffee=cylinder(mug,Vector3(0,.012,0),.057,.005,"402216")
	coffee.visible=false
	stream=cylinder(brewer,Vector3(0,.202,.145),.006,.275,"743720")
	stream.hide()
	var torus=TorusMesh.new()
	torus.inner_radius=.036
	torus.outer_radius=.05
	mesh(mug,torus,Vector3(.095,.079,0),PAPER).rotation.x=PI/2
	sign3(mug,Vector3(0,.073,.074),"02",.052,GREEN)
	steam=flakes(mug,Vector3(0,.15,0),24,.011,.04,false)
	steam.emitting=false
	cylinder(d,Vector3(.245,.906,.235),.197,.025,PAPER,.215)
	sandwich=group(d,Vector3(.245,.919,.235))
	for i in 3:
		var slice=group(sandwich,Vector3((i-1)*.075,0,0))
		for j in 5:
			var part=box(slice,Vector3(0,.012+j*.018,0),Vector3(.0749,.018,.166+j%2*.014),["bd7633","f2d794","759332","b2594d","e1a559"][j])
			part.position.y-=.003
		for crumb in 12:
			oval(slice,Vector3(rng.randf_range(-.036,.036),.091,rng.randf_range(-.055,.055)),Vector3(.004,.003,.008),PAPER)
	interact(d,Vector3(.245,.998,.235),Vector3(.41,.21,.39),"eat")

func ceiling(x,z,color,energy):
	box(self,Vector3(x,2.911,z),Vector3(1.48,.13,.38),TRIM)
	tube=box(self,Vector3(x,2.833,z),Vector3(1.36,.04,.282),color,-1)
	return lamp(self,Vector3(x,2.61,z),color,energy,5.3,true)

func hall():
	for i in 6:
		var x=3.5-i*3
		wall(x-.94,-2.8,1.12)
		var w=group(self,Vector3(x+.56,0,-2.8))
		barrier(w,Vector3(0,1.5,0),Vector3(1.9,3,.16))
		box(w,Vector3(0,.485,0),Vector3(1.88,.97,.16),"647971",2)
		box(w,Vector3(0,2.79,0),Vector3(1.88,.42,.16),WALL,2)
		box(w,Vector3(0,.97,0),Vector3(2,.079,.42),WALL)
		for y in [1,2.15,2.57]: box(w,Vector3(0,y,0),Vector3(1.89,.054,.165),IRON)
		for off in [-.91,0,.91]: box(w,Vector3(off,1.78,0),Vector3(.068,1.61,.14),IRON)
		box(w,Vector3(0,1,-.17),Vector3(1.86,.11,.21),"c7daed")
		shadow(w,Vector3(0,.007,.19),2.29,.89)
		for j in 17:
			for depth in [.17,.27]:
				cylinder(w,Vector3(-.64+.08*j,.51,depth),.034,.62,"837864")
			for y in [.21,.81]:
				box(w,Vector3(-.64+.08*j,y,.22),Vector3(.074,.084,.173),"867965")
		for y in [.23,.76]:
			cylinder(w,Vector3(0,y,.225),.038,3,TRIM).rotation.z=PI/2
		barrier(w,Vector3(0,.45,.21),Vector3(1.49,.89,.23))
		cylinder(w,Vector3(-1.09,1.5,.17),.04,3,TRIM)
		if i<4 and i>0 or i==5:
			var l=group(self,Vector3(x,0,-.12))
			panel(l,Vector3(1.,1.62,.023),.42,.528,6 if i==5 else 2)
			l.rotation.y=PI
			box(l,Vector3(0,1.14,0),Vector3(1.27,2.28,.14),IRON)
			box(l,Vector3(0,1.105,.08),Vector3(1.12,2.21,.06),GREEN,2)
			box(l,Vector3(.43,1.04,.154),Vector3(.18,.04,.1),BRASS)
			sign3(l,Vector3(0,1.57,.12),["","АРХИВ","103","104","","ЩИТОВАЯ"][i],.092)
	for z in [-.33,-.51]:
		cylinder(self,Vector3(-4,2.73,z),.052,18,IRON).rotation.z=PI/2
		for i in 12: cylinder(self,Vector3(4-i*1.5,2.73,z),.068,.071,TRIM).rotation.z=PI/2
	for x in [2,-2,-10]:
		ceiling(x,-1.47,"d6ede2",.89)
	flicker=ceiling(-6,-1.47,"b1dcdf",.84)
	for x in [-12.77,-4,1.4]:
		var tag=group(self,Vector3(x,2.49,-1.43))
		tag.rotation.y=PI/2
		box(tag,Vector3.ZERO,Vector3(.84,.24,.055),"106453",-1)
		sign3(tag,Vector3(0,0,.035),"ВЫХОД  ↑",.127)
		box(tag,Vector3(0,.31,0),Vector3(.044,.4,.042),IRON)
	var cam=group(self,Vector3(4.62,2.48,-.81))
	box(cam,Vector3(.19,.02,0),Vector3(.33,.077,.077),IRON)
	cam.look_at(Vector3(.23,1.04,-1.65))
	box(cam,Vector3.ZERO,Vector3(.253,.202,.456),PAPER)
	box(cam,Vector3(0,0,-.231),Vector3(.23,.18,.03),DARK)
	cylinder(cam,Vector3(0,0,-.28),.073,.099,IRON).rotation.x=PI/2
	cylinder(cam,Vector3(0,0,-.331),.054,.01,"213d57").rotation.x=PI/2
	box(cam,Vector3(.087,.062,-.25),Vector3(.022,.016,.01),"ff3623",-1)
	sign3(self,Vector3(4.88,2.04,-.54),"CAM  02",.102,PAPER,-PI/2)
	var feed=SubViewport.new()
	feed.size=Vector2i(320,240)
	feed.render_target_update_mode=SubViewport.UPDATE_DISABLED
	add_child(feed)
	security=Camera3D.new()
	feed.add_child(security)
	security.global_transform=cam.global_transform.translated_local(Vector3(0,0,-.38))
	security.fov=71
	monitor.material_override=StandardMaterial3D.new()
	monitor.material_override.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	monitor.material_override.albedo_texture=feed.get_texture()
	monitor.material_override.albedo_color=Color("89ffc9")
	var gen=group(self,Vector3(-3.73,0,.98))
	gen.rotation.y=PI/2
	solid(gen,Vector3(0,.53,0),Vector3(1.45,1.06,.53),"965333",2)
	for i in 11: box(gen,Vector3(-.33,.23+i*.06,.27),Vector3(.58,.038,.03),IRON)
	box(gen,Vector3(.33,.62,.27),Vector3(.54,.56,.042),DARK)
	cylinder(gen,Vector3(.32,.68,.32),.127,.074,PAPER).rotation.x=PI/2
	box(gen,Vector3(.32,.69,.36),Vector3(.015,.194,.013),IRON).rotation.z=.64
	box(gen,Vector3(.32,.416,.326),Vector3(.18,.056,.07),"ff4427",-1)
	panel(gen,Vector3(-.333,.625,.293),.594,.643,6)
	sign3(gen,Vector3(0,1.43,-.14),"РЕЗЕРВ   /   ГЕНЕРАТОР",.094)
	interact(gen,Vector3(0,.65,.27),Vector3(1.45,1.31,.26),"generator")
	lamp(gen,Vector3(.33,.66,.53),"ff5827",.61,1.32)
	interact(self,Vector3(1.47,.5,1.2),Vector3(1.24,.8,.122),"break_room")
	interact(self,Vector3(-1,.52,1.2),Vector3(3.43,.88,.13),"desk")

func flakes(parent,at,count,radius,span,snow):
	var p=GPUParticles3D.new()
	parent.add_child(p)
	p.position=at
	p.amount=count
	p.lifetime=5. if snow else 1.24
	p.preprocess=p.lifetime if snow else 0
	p.visibility_aabb=AABB(Vector3(-30,-12,-30),Vector3(60,24,60))
	var m=ParticleProcessMaterial.new()
	m.emission_shape=ParticleProcessMaterial.EMISSION_SHAPE_BOX
	m.emission_box_extents=Vector3(span,.01,span)
	m.gravity=Vector3(.25,-.42,.09) if snow else Vector3(.06,.22,0)
	m.direction=Vector3(.46,-1,0) if snow else Vector3.UP
	m.spread=24
	m.initial_velocity_min=.64 if snow else .13
	m.initial_velocity_max=1.09 if snow else .26
	m.scale_min=.4
	m.scale_max=1.35
	var fade=Gradient.new()
	fade.colors=PackedColorArray([Color(1,1,1,.85 if snow else .26),Color(1,1,1,0)])
	m.color_ramp=GradientTexture1D.new()
	m.color_ramp.gradient=fade
	p.process_material=m
	var q=QuadMesh.new()
	q.size=Vector2(radius,radius*1.68)
	var a=StandardMaterial3D.new()
	a.billboard_mode=BaseMaterial3D.BILLBOARD_ENABLED
	a.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	a.vertex_color_use_as_albedo=true
	var soft=GradientTexture2D.new()
	soft.width=32
	soft.height=32
	soft.fill=GradientTexture2D.FILL_RADIAL
	soft.fill_from=Vector2(.5,.5)
	soft.fill_to=Vector2(1,.5)
	soft.gradient=Gradient.new()
	soft.gradient.colors=PackedColorArray([Color.WHITE,Color(1,1,1,0)])
	a.albedo_texture=soft
	a.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	q.material=a
	p.draw_pass_1=q
	return p

func building(x,z,w,h,yaw):
	var b=group(self,Vector3(x,0,z))
	b.rotation.y=yaw
	solid(b,Vector3(0,h/2,-3),Vector3(w,h,6),"534e4b",2)
	var bays=maxi(2,roundi(w/3.5))
	var floors=maxi(2,roundi(h/3.))
	var facade=StandardMaterial3D.new()
	facade.albedo_texture=preload("res://scenes/patrol/flats.jpg")
	facade.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	facade.uv1_scale=Vector3(bays*.25,floors*.25,1)
	facade.uv1_offset=Vector3(rng.randi_range(0,3)*.25,rng.randi_range(0,3)*.25,0)
	var panel=QuadMesh.new()
	panel.size=Vector2(w,h)
	var n=mesh(b,panel,Vector3(0,h*.5,.014),IRON)
	n.material_override=facade
	for i in floors:
		var y=h*i/floors
		box(b,Vector3(0,y+.031,.045),Vector3(w,.106,.23),TRIM)
		for j in bays:
			var x0=w*((j+.5)/bays-.5)
			var col=posmod(j+roundi(facade.uv1_offset.x*4),4)
			if col==1:
				var balcony=QuadMesh.new()
				balcony.size=Vector2(w/bays*.974,h/floors*.97)
				var glass=mesh(b,balcony,Vector3(x0,y+h/floors*.5,.61),DARK)
				glass.material_override=facade.duplicate()
				glass.material_override.uv1_scale=Vector3(.243,.243,1)
				glass.material_override.uv1_offset=Vector3(.254,facade.uv1_offset.y+(floors-i-1)*.25+.004,0)
				box(b,Vector3(x0,y,.31),Vector3(w/bays,.16,.71),TRIM)
				for side in [-1,1]: box(b,Vector3(x0+side*w/bays*.485,y+h/floors*.5,.31),Vector3(.063,h/floors,.61),IRON)
			else:
				box(b,Vector3(x0,y+.57,.123),Vector3(w/bays*.69,.075,.29),"a5b6be")
	for side in [-1,1]:
		cylinder(b,Vector3(side*(w*.5-.23),h/2,.17),.083,h,IRON)

func courtyard():
	for i in 5: building(-35+15*i,-20,14.8,12+rng.randi_range(0,6)*3,0)
	building(-26,-3,19,15,PI/2)
	building(-19,7,13,9,PI)
	building(-4,-11,5,9,0)
	building(4,-11,6,6,0)
	box(self,Vector3(-13.01,5,-1.4),Vector3(.3,4,3),TRIM,2)
	box(self,Vector3(-4,.008,-15),Vector3(66,.03,6),DARK)
	for i in 18: box(self,Vector3(-32+i*3.5,.029,-15),Vector3(1.72,.012,.127),WALL)
	barrier(self,Vector3(-8,1,-12),Vector3(44,3,.22))
	barrier(self,Vector3(5,1,-8),Vector3(.26,3,11))
	solid(self,Vector3(-8.5,1.5,5),Vector3(9,3,.27),TRIM,2)
	# Snowbanks, steam vents, service door and cables along the rear facade.
	for i in 12:
		var x=-11.2+i*1.35
		oval(self,Vector3(x,0,-3.22),Vector3(2.4,rng.randf_range(.27,.75),1.14),"d5dfe6")
		box(self,Vector3(x,3.55,-2.8),Vector3(1.38,1.1,.2),TRIM,2)
	for x in [-12.4,-7.7,.7]:
		cylinder(self,Vector3(x,1.98,-3.11),.089,3.96,IRON)
		for y in [.43,1.82,3.07]: cylinder(self,Vector3(x,y,-3.11),.118,.083,TRIM)
	for z in [-6,-8]:
		cylinder(self,Vector3(-16,.066,z),.64,.1,TRIM)
		for j in 9: box(self,Vector3(-16,.118,z-.34+j*.084),Vector3(.73,.01,.03),DARK)
		flakes(self,Vector3(-16,.13,z),64,.16,.28,false)
	for i in 16:
		var wire=box(self,Vector3(-23+i*1.65,6.3+pow((i-8)*.16,2),-7),Vector3(1.76,.024,.024),DARK)
		wire.rotation.z=(i-8)*.031
	for i in 6:
		var post=group(self,Vector3(-24.4,0,-9.6+i*2.7))
		cylinder(post,Vector3(0,1.73,0),.24,3.5,"463a33",.09)
		for j in 5:
			var branch=group(post,Vector3(0,1.32+.41*j,0))
			branch.rotation.y=j*2.14
			cylinder(branch,Vector3(.6,.62,0),.092,1.84,"514745",.018).rotation.z=-.76
			cylinder(branch,Vector3(1.19,1.55,.18),.036,1.16,"514745",.009).rotation.x=.33
		oval(post,Vector3.ZERO,Vector3(2.68,.74,2.18),"d9e3eb")
	# Line the sides of the yard with physical walls rather than open seams.
	solid(self,Vector3(-25.93,1,-11),Vector3(.27,2,4),TRIM)
	solid(self,Vector3(-13.1,1.5,3.42),Vector3(.28,3,6.95),TRIM,2)
	for i in 22:
		var x=-25+i*1.4
		box(self,Vector3(x,.46,-12),Vector3(.058,.92,.058),IRON)
		for y in [.35,.85]: box(self,Vector3(x,y,-12),Vector3(1.41,.054,.05),TRIM)
	for x in [-22,-10,0]:
		cylinder(self,Vector3(x,2.4,-10),.12,4.8,IRON,.058)
		cylinder(self,Vector3(x,4.76,-10),.36,.23,IRON,.14)
		cylinder(self,Vector3(x,4.635,-10),.29,.033,"ffe5ad",.29,-1)
		lamp(self,Vector3(x,4.44,-10),"ffac59",5.5,9)
		for j in 4:
			oval(self,Vector3(x+rng.randf_range(-1,1),0,-11.4),Vector3(3.3,rng.randf_range(.41,1.1),1.5),"cfdfed")
	for x in [-21,-18]:
		solid(self,Vector3(x,.62,4.5),Vector3(2.42,1.24,1.39),GREEN,2)
		box(self,Vector3(x,1.26,4.5),Vector3(2.54,.12,1.48),IRON)
		box(self,Vector3(x,1.37,4.5),Vector3(2.49,.13,1.42),PAPER)
		for i in 7: box(self,Vector3(x-.96+i*.32,.66,3.8),Vector3(.06,1.1,.07),TRIM)
	ash=group(self,Vector3(-13.66,0,-2.59))
	cylinder(ash,Vector3(0,.43,0),.18,.86,IRON,.15)
	cylinder(ash,Vector3(0,.862,0),.195,.044,TRIM)
	barrier(ash,Vector3(0,.44,0),Vector3(.39,.89,.39))
	for i in 10: cylinder(ash,Vector3(rng.randf_range(-.11,.11),.894,rng.randf_range(-.11,.11)),.009,.055,BRASS).rotation.z=1.5
	sign3(self,Vector3(-13.11,1.56,-2.46),"МЕСТО ДЛЯ\nКУРЕНИЯ",.086,PAPER,-PI/2)
	interact(ash,Vector3(0,.91,0),Vector3(.61,1.35,.61),"smoke")
	box(self,Vector3(-13.35,2.81,-1.38),Vector3(1.38,.13,3.22),IRON)
	box(self,Vector3(-13.28,2.68,-1.38),Vector3(.33,.12,.87),"ffd195",-1)
	lamp(self,Vector3(-13.6,2.43,-1.38),"ffae61",2.5,5,true)
	flakes(self,Vector3(-19,6,-6),3900,.014,6,true)
	flakes(self,Vector3(-3,6,-10),4700,.014,7,true)
	car=group(self)
	box(car,Vector3(0,.607,0),Vector3(4.6,.64,1.83),"5d2f27")
	shadow(car,Vector3(0,.032,0),6.2,2.9)
	box(car,Vector3(-.18,1.115,0),Vector3(2.55,.61,1.69),DARK)
	for side in [-1,1]:
		box(car,Vector3(-.18+1.32*side,1.145,0),Vector3(.13,.74,1.62),"1c262e").rotation.z=side*.68
		box(car,Vector3(-.12,1.15,.85*side),Vector3(.083,.59,.049),"5d2f27")
		box(car,Vector3(0,.62,.927*side),Vector3(4.4,.046,.039),TRIM)
		box(car,Vector3(side*2.28,.43,0),Vector3(.17,.18,1.87),IRON)
	box(car,Vector3(-.18,1.43,0),Vector3(2.51,.063,1.7),TRIM)
	for s in [-1,1]:
		for t in [-1,1]:
			cylinder(car,Vector3(s*1.46,.362,t*.865),.35,.21,DARK).rotation.x=PI/2
			box(car,Vector3(2.31*s,.7,t*.63),Vector3(.051,.21,.42),"ffdc98" if s==1 else "ff3120",-1)
	lamp(car,Vector3(3,.72,0),"ffe7ac",3.1,5.2)
