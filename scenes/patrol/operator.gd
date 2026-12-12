extends "res://scenes/patrol/anatomy.gd"

const JACKET="35434a"
const SEAM="536267"
var player: CharacterBody3D
var view: Camera3D
var beam: SpotLight3D
var arms=[]
var legs=[]
var torso: Node3D
var cigarette: Node3D
var smoke: GPUParticles3D
var breath: GPUParticles3D
var phase=0.
var stride=0.
var pitch=-.24
var yaw=0.
var pickup=0.
var withdraw=0.
var stow=0.
var space_check=PhysicsShapeQueryParameters3D.new()
var pinch_error=0.
var snack=false
var sway=0.
var grab=0.
var raise=0.
var reach=0.
var contact=Vector3.ZERO
var brace=0.
var grip: Node3D
var lower=0.

func operator():
	player=CharacterBody3D.new()
	add_child(player)
	player.floor_snap_length=.2
	var c=CollisionShape3D.new()
	c.shape=CapsuleShape3D.new()
	c.shape.radius=.29
	c.shape.height=1.79
	c.position.y=.9
	player.add_child(c)
	space_check.shape=SphereShape3D.new()
	space_check.shape.radius=.143
	space_check.collision_mask=3
	space_check.collide_with_areas=true
	space_check.exclude=[player.get_rid()]
	view=Camera3D.new()
	player.add_child(view)
	view.near=.026
	view.fov=73
	view.current=true
	beam=SpotLight3D.new()
	view.add_child(beam)
	beam.position=Vector3(.09,-.09,0)
	beam.spot_range=13
	beam.spot_angle=24
	beam.spot_attenuation=2.
	beam.light_energy=4.4
	beam.light_color=Color("fcefd7")
	beam.shadow_enabled=true
	beam.hide()
	torso=group(player)
	var jacket=oval(torso,Vector3(0,1.18,.094),Vector3(.51,.727,.35),JACKET)
	jacket.material_override=fabric(3,"91acc4")
	oval(torso,Vector3(0,.92,.07),Vector3(.437,.317,.32),IRON)
	box(torso,Vector3(0,1.19,-.078),Vector3(.014,.473,.016),TRIM)
	box(torso,Vector3(0,.998,-.091),Vector3(.098,.063,.029),BRASS)
	for s in [-1,1]:
		panel(torso,Vector3(.114*s,1.266,-.067),.129,.105,3)
		cylinder(torso,Vector3(.114*s,1.292,-.073),.008,.009,BRASS).rotation.x=PI/2
		var boot=group(player)
		oval(boot,Vector3(0,.103,-.057),Vector3(.166,.174,.322),DARK).material_override=fabric(4)
		oval(boot,Vector3(0,.047,-.057),Vector3(.17,.082,.334),"181817")
		for i in 4: box(boot,Vector3(0,.177,-.036-i*.025),Vector3(.11,.009,.012),TRIM)
		legs.append([limb(.116,.092,IRON),limb(.094,.074,IRON),boot,oval(player,Vector3.ZERO,Vector3(.187,.192,.189),IRON)])
		var rig=hand_rig(s)
		var roll=tailored([[0.,.072,.066],[.11,.078,.073],[.31,.074,.071],[.49,.069,.069,0,0,.62],[.64,.073,.072],[.88,.071,.071],[1.,.06,.062]],3,"cfc6ac")
		arms.append([sleeve(),forearm(),rig,roll])
	grip=group(view)
	# Local origin is the pinch point on the filter, not the centre of the paper tube.
	cigarette=group(arms[1][2])
	cylinder(cigarette,Vector3(0,0,-.035),.00395,.055,PAPER).rotation.x=PI/2
	cylinder(cigarette,Vector3(0,0,.005),.004,.025,BRASS).rotation.x=PI/2
	cylinder(cigarette,Vector3(0,0,-.064),.004,.003,"ff6025",.004,-1).rotation.x=PI/2
	smoke=flakes(cigarette,Vector3(0,0,-.066),42,.013,.003,false)
	cigarette.hide()
	breath=flakes(view,Vector3(0,-.145,-.232),34,.059,.028,false)
	breath.emitting=false

func limb(r,t,color):
	var cloth=cylinder(player,Vector3.ZERO,r,1.,color,t)
	cloth.material_override=fabric(3,"6e89a8")
	return cloth

func align_segment(n,a,b):
	n.position=(a+b)*.5
	n.quaternion=Quaternion(Vector3.UP,(b-a).normalized())
	n.scale.y=a.distance_to(b)+.03

func animate_body(t,dt):
	var crouch=lower*.44
	var lift=sin(t*1.95)*.005+sin(phase*2.-1.57)*stride*.021
	torso.position.y=lift-crouch
	view.position=Vector3(.022*stride*sin(phase),1.655+lift-crouch,-.135-.112*smoothstep(.72,1.5,-pitch))
	view.rotation=Vector3(pitch+lift*.15,0,sin(phase)*.011*stride+sway)
	sway=lerpf(sway,0.,minf(1,dt*9))
	# Sweep at chest level. Fold the elbow before the hand or a carried prop hits a wall.
	if grab>0:
		space_check.transform=Transform3D(Basis.IDENTITY,player.to_global(Vector3(0,1.48-lower*.44,0)))
		space_check.motion=player.basis*Vector3(.21,0,-.63)
		var fractions=get_world_3d().direct_space_state.cast_motion(space_check)
		var need=1.-fractions[0] if not fractions.is_empty() else 0.
		withdraw=move_toward(withdraw,need,dt*(12. if need>withdraw else 4.))
	else: withdraw=0.
	var retract=maxf(withdraw,smoothstep(.57,1.19,absf(pitch))*.48)*(1.-raise)
	var travel=Vector3(.16,-.216,-.39)+Vector3(-.12,-.17,.348)*retract
	travel.y+=sin(t*2.7)*.003+sin(phase)*.009*stride-.41*stow
	var mouth=Vector3(.003,-.129,-.152) if snack else Vector3(.012,-.196,-.148)
	grip.position=travel.lerp(mouth,raise)
	grip.rotation=Vector3(.018+raise*(.07 if snack else .84),.038,-.023+raise*.12)
	if pickup>0:
		var home=contact+Vector3.UP*.009
		var carry=grip.global_position
		var clear=home+Vector3(0,.026,.29)
		var amount=1.-pickup
		grip.global_position=home.lerp(clear,smoothstep(0.,.39,amount)).lerp(carry,smoothstep(.36,1.,amount))
		grip.global_basis=Basis.IDENTITY.slerp(grip.global_basis,amount)
	for i in 2:
		var s=i*2-1
		var cycle=phase+i*PI
		var swing=sin(cycle)*stride
		var high=maxf(0,cos(cycle))*stride
		var leg=legs[i]
		var ankle=Vector3(s*.128,.14+high*.108,-.096-s*.041-swing*.264)
		var knee=Vector3(s*.146,.525+high*.079-crouch*.4,-.125-swing*.161-.37*lower)
		align_segment(leg[0],Vector3(s*.112,.922-crouch,.066),knee)
		align_segment(leg[1],knee,ankle)
		leg[2].position=ankle-Vector3.UP*.14
		leg[2].rotation=Vector3(high*.23,-s*.104,0)
		leg[3].position=knee
		var a=arms[i]
		var shoulder=Vector3(s*.225,1.417+lift-crouch,.049)
		var wrist=Vector3(.244*s,.932+lift-crouch,-.218+.133*swing)
		var resting_ray=PhysicsRayQueryParameters3D.create(player.to_global(Vector3(0,1.05,0)),player.to_global(wrist+Vector3(.049*s,-.056,-.18)),1,[player.get_rid()])
		var obstacle=get_world_3d().direct_space_state.intersect_ray(resting_ray)
		if not obstacle.is_empty():
			wrist.z=maxf(wrist.z,player.to_local(obstacle.position).z+.16)
			wrist.x*=.78
		var weight=reach if i==0 else grab
		var pose=Basis.IDENTITY
		if i==1:
			var offset=Vector3(.147,.078,.093)
			pose=grip.global_basis*Basis(Vector3.UP,.115)*Basis(Vector3.FORWARD,PI*.5)
			var hand_target=grip.to_global(offset)
			if snack:
				pose=grip.global_basis*Basis(Vector3.UP,1.22)*Basis(Vector3.FORWARD,2.52)
				hand_target=grip.to_global(Vector3(.141,-.032,.04))
			if cigarette.visible:
				var smoke_pose=Basis.from_euler(Vector3(.19,1.01,-1.47)).slerp(Basis.from_euler(Vector3(.04,1.49,-1.52)),raise)
				pose=view.global_basis*smoke_pose
				var point=Vector3(.125,-.136,-.321).lerp(Vector3(.006,-.074,-.068),raise)
				point+=Vector3(-.051,-.13,.221)*retract
				point.y+=sin(t*2)*.004+sin(phase)*stride*.007
				hand_target=view.to_global(point)-pose*Vector3(-.022,-.011,-.149)
			wrist=wrist.lerp(player.to_local(hand_target),grab)
		if i==0 or brace>0:
			weight=maxf(weight,brace)
			var aim=player.to_local(contact)
			aim.x+=s*.127*brace
			wrist=wrist.lerp(shoulder+(aim-shoulder).limit_length(.773),weight)
		# Bend at the elbow with a stable pole. The shoulder leans into the last part of a reach.
		var span=wrist-shoulder
		shoulder+=span.normalized()*maxf(0.,span.length()-.659)
		span=wrist-shoulder
		var pole=Vector3(s*.46,-.91,.54).slide(span.normalized()).normalized()
		var elbow=shoulder+span*.52+pole*sqrt(maxf(.001,.333*.333-span.length_squared()*.25))
		aim_limb(a[0],shoulder,elbow)
		aim_limb(a[1],elbow,wrist)
		aim_limb(a[3],elbow.lerp(wrist,.02),elbow.lerp(wrist,.235))
		var hand=a[2]
		hand.position=wrist
		var curl=.31+.055*sin(t*2)+(.52*grab if i else -.24*reach)
		var hand_pitch=lerpf(-1.04,pitch*.78+raise*.12,weight)
		if i==0 and reach>0 or brace>0:
			var delta=player.to_local(contact)-wrist
			hand_pitch=lerpf(hand_pitch,atan2(delta.y,maxf(.01,-delta.z)),weight)
		hand.rotation=Vector3(hand_pitch,s*(.064+.228*weight),-s*1.41)
		if i==1 and grab>0:
			hand.basis=hand.basis.slerp(player.global_basis.inverse()*pose,grab)
			if snack: curl=.31
		flex(hand,s,curl,cigarette.visible and i==1,brace>.45)
		if i==1 and cigarette.visible: seat_filter(hand)

func seat_filter(hand):
	# Derive the filter axis from the two animated finger segments every frame.
	var index_tip=hand.get_bone_global_pose(3).origin
	var middle_tip=hand.get_bone_global_pose(6).origin
	var along=(index_tip-hand.get_bone_global_pose(2).origin).normalized()
	var across=(middle_tip-index_tip).slide(along).normalized()
	var axis=across.cross(along).normalized()
	var near_index=index_tip+along*.002
	var near_middle=middle_tip+along*(near_index-middle_tip).dot(along)
	cigarette.position=(near_index+near_middle)*.5
	cigarette.basis=Basis.looking_at(axis,along)
	pinch_error=absf(near_index.distance_to(near_middle)-.026)

