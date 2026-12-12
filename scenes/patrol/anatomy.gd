extends "res://scenes/patrol/world.gd"

# Cross sections run along local -Z. Each skin vertex carries the two nearest joint weights.
func rings(st,sections,steps,bones=[],offset=Vector3.ZERO,turn=Basis.IDENTITY):
	var last=[]
	for j in sections.size():
		var row=sections[j]
		var current=[]
		for k in steps+1:
			var a=TAU*k/steps
			var x=cos(a)
			var y=sin(a)
			var rel=Vector3(row[1]*x,row[2]*y,-row[0])
			if row.size()>3: rel.x+=row[3]
			if row.size()>4: rel.y+=row[4]
			var normal=turn*Vector3(x*row[2],y*row[1],0).normalized()
			var color=Color.WHITE*(.83+.14*y+.03*sin(a*3.))
			if row.size()>5: color*=row[5]
			color.a=1.
			current.append([offset+turn*rel,normal,Vector2(float(k)/steps,float(j)/(sections.size()-1)),color,j])
			if k>0 and j>0:
				for v in [last[k-1],last[k],current[k],last[k-1],current[k],current[k-1]]:
					if not bones.is_empty():
						var b=bones[v[4]]
						st.set_bones(PackedInt32Array([b[0],b[1],0,0]))
						st.set_weights(PackedFloat32Array([1.-b[2],b[2],0.,0.]))
					st.set_uv(v[2])
					st.set_color(v[3])
					st.set_normal(v[1])
					st.add_vertex(v[0])
		last=current

func skin_mesh(parent,st,tile,tint):
	st.index()
	var n=MeshInstance3D.new()
	n.mesh=st.commit()
	n.material_override=fabric(tile,tint)
	parent.add_child(n)
	return n

func joint(rig,id,parent,point):
	var i=rig.get_bone_count()
	rig.add_bone(id)
	rig.set_bone_parent(i,parent)
	rig.set_bone_rest(i,Transform3D(Basis.IDENTITY,point))
	rig.reset_bone_pose(i)
	return i

func hand_rig(side):
	var rig=Skeleton3D.new()
	player_node().add_child(rig)
	joint(rig,"wrist",-1,Vector3.ZERO)
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var palm=[[-.032,.032,.023],[0.,.031,.021],[.013,.032,.02,0,0,.83],[.037,.044,.024,-.004*side,-.003],[.066,.046,.023,0,-.002],[.088,.046,.018],[.099,.042,.014],[.105,.036,.005],[.106,.001,.001]]
	var base_weights=[]
	for row in palm: base_weights.append([0,0,0.])
	rings(st,palm,12,base_weights)
	for f in 5:
		var thumb=f==4
		var point=Vector3(side*(-.033+f*.022),-.001,[ -.09,-.093,-.089,-.081,-.037][f])
		if thumb: point=Vector3(-.028*side,-.011,-.038)
		var axis=Basis(Vector3.UP,(.84 if thumb else .047*(1.4-f))*side)
		if thumb: axis=Basis(Vector3.RIGHT,-.38)*axis
		var length=[.084,.092,.085,.068,.074][f]
		var width=[.012,.0124,.0118,.0106,.015][f]
		var m=joint(rig,"base_"+str(f),0,point)
		var p=joint(rig,"middle_"+str(f),m,axis*Vector3(0,0,-length*.43))
		var e=joint(rig,"tip_"+str(f),p,axis*Vector3(0,0,-length*.31))
		var sections=[]
		for pair in [[-.102,1.08],[.06,1.04],[.326,.86],[.43,.97],[.51,.85],[.67,.76],[.74,.81],[.81,.735],[.94,.671],[.994,.4],[1.01,.026]]:
			sections.append([length*pair[0],width*pair[1],width*pair[1]*.925,0.,0.,.74 if pair[0] in [.43,.74] else 1.])
		var weights=[[0,m,.2],[0,m,.8],[m,p,0.],[m,p,.48],[m,p,1.],[p,e,0.],[p,e,.53],[p,e,1.],[e,e,0.],[e,e,0.],[e,e,0.]]
		rings(st,sections,8,weights,point,axis)
		# Flattened nail bed follows the distal phalanx.
		rings(st,[[.814*length,.003,.0004],[.88*length,.005,.0008],[.958*length,.004,.0005]],6,[[e,e,0.],[e,e,0.],[e,e,0.]],point+axis*Vector3(0,width*.645,0),axis)
	var skin=skin_mesh(rig,st,5,"ffebdb")
	skin.skeleton=NodePath("..")
	skin.skin=rig.create_skin_from_rest_transforms()
	return rig

func player_node():
	return get("player")

func flex(rig,s,amount,pinch,flat):
	for j in 4:
		var bend=amount*(.91+j*.055)
		if pinch and j<2: bend=.165
		if flat: bend=.08
		rig.set_bone_pose_rotation(1+j*3,Quaternion(Vector3.UP,(j-1.45)*s*(-.015 if pinch else .01))*Quaternion(Vector3.RIGHT,-bend*.88))
		rig.set_bone_pose_rotation(2+j*3,Quaternion(Vector3.RIGHT,-bend*1.28))
		rig.set_bone_pose_rotation(3+j*3,Quaternion(Vector3.RIGHT,-bend*.63))
	rig.set_bone_pose_rotation(13,Quaternion(Vector3.FORWARD,-s*amount*.51)*Quaternion(Vector3.UP,-s*amount*.73))
	rig.set_bone_pose_rotation(14,Quaternion(Vector3.UP,-s*(.21+amount*.53)))
	rig.set_bone_pose_rotation(15,Quaternion(Vector3.RIGHT,-.22*amount))

func tailored(sections,tile,tint):
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	rings(st,sections,12)
	return skin_mesh(player_node(),st,tile,tint)

func sleeve():
	return tailored([[-.04,.02,.02],[0.,.084,.093],[.19,.1,.102],[.42,.084,.085],[.47,.089,.092,0,0,.67],[.52,.092,.095],[.64,.077,.081],[.71,.086,.079],[.73,.076,.073,0,0,.56],[.79,.084,.084],[.94,.083,.086],[1.04,.071,.062],[1.08,.025,.023]],3,"8ba8bf")

func forearm():
	return tailored([[-.1,.035,.038],[0.,.056,.059],[.18,.063,.064],[.32,.058,.056],[.53,.048,.045],[.76,.037,.036],[.91,.033,.026],[.985,.035,.025],[1.04,.031,.023]],5,"ffe8d7")

func aim_limb(part,start,end):
	part.position=start
	part.quaternion=Quaternion(Vector3.FORWARD,(end-start).normalized())
	part.scale.z=start.distance_to(end)
